-- Fila de pedidos entre o Claude e o celular. Rode uma vez no SQL Editor do seu projeto no Supabase.
-- O esquema "energia" nao fica exposto na API. O celular so alcanca duas funcoes, e so com o segredo dele.
-- Request queue between Claude and the phone. Run once in your Supabase project's SQL Editor.
-- The "energia" (power) schema is not exposed by the API. The phone reaches only two functions, using its own secret.
create schema energia;
revoke all on schema energia from public, anon, authenticated;

create table energia.aparelhos (
  nome text primary key check (nome in ('pc','ponte')),
  chave_sha256 text,
  mac text,
  visto timestamptz,
  estado text
);
create table energia.pedidos (
  id uuid primary key default gen_random_uuid(),
  acao text not null check (acao in ('ligar','desligar','hibernar')),
  status text not null default 'pendente' check (status in ('pendente','aceito','cancelar','cancelado','concluida','falhou','expirado')),
  resultado text,
  criado timestamptz not null default now(),
  expira timestamptz not null default now() + interval '3 minutes',
  atualizado timestamptz not null default now()
);
alter table energia.aparelhos enable row level security;
alter table energia.pedidos enable row level security;
revoke all on all tables in schema energia from public, anon, authenticated;

-- Limpeza interna: vence o que passou do prazo / housekeeping: expires stale requests
create function energia.arrumar() returns void language plpgsql set search_path to '' as $$
begin
  update energia.pedidos set status = 'expirado', resultado = 'O aparelho não pegou o pedido a tempo.', atualizado = now()
   where status = 'pendente' and expira < now();
  update energia.pedidos set status = 'falhou', atualizado = now(),
         resultado = case when acao = 'ligar' then 'O sinal foi enviado, mas o PC não apareceu em 5 minutos.' else 'O PC aceitou o pedido e não confirmou.' end
   where status in ('aceito','cancelar') and atualizado < now() - interval '5 minutes';
  delete from energia.pedidos where criado < now() - interval '30 days';
end $$;

-- Usadas pelo Claude, pelo conector do Supabase / called by Claude through the Supabase connector
-- ver = status, pedir = request, cancelar = cancel, acompanhar = follow
create function energia.ver() returns jsonb language sql set search_path to '' as $$
  with c as (select coalesce((select visto > clock_timestamp() - interval '45 seconds' from energia.aparelhos where nome = 'ponte'), false) as no_ar)
  select jsonb_build_object(
    'celular', jsonb_build_object('no_ar', c.no_ar, 'visto_ha_segundos', (select round(extract(epoch from clock_timestamp() - visto)) from energia.aparelhos where nome = 'ponte'), 'estado', (select estado from energia.aparelhos where nome = 'ponte')),
    'pc', jsonb_build_object('estado', case when c.no_ar then coalesce((select estado from energia.aparelhos where nome = 'pc'), 'desconhecido') else 'desconhecido' end,
      'visto_ligado_ha_segundos', (select round(extract(epoch from clock_timestamp() - visto)) from energia.aparelhos where nome = 'pc')))
  from c
$$;

create function energia.pedir(p_acao text) returns jsonb language plpgsql set search_path to '' as $$
declare v jsonb; pc text; v_id uuid; m text;
begin
  perform energia.arrumar();
  v := energia.ver(); pc := v->'pc'->>'estado';
  m := case
    when p_acao not in ('ligar','desligar','hibernar') then 'ação desconhecida'
    when not (v->'celular'->>'no_ar')::boolean then 'o celular de casa está fora do ar'
    when exists (select 1 from energia.pedidos where status in ('pendente','aceito','cancelar')) then 'já existe um pedido em andamento'
    when p_acao = 'ligar' and pc = 'ligado' then 'o PC já está ligado'
    when p_acao <> 'ligar' and pc <> 'ligado' then 'o PC já está desligado ou não responde na rede'
  end;
  if m is not null then return jsonb_build_object('mandado', false, 'motivo', m, 'aparelhos', v); end if;
  insert into energia.pedidos (acao) values (p_acao) returning id into v_id;
  return jsonb_build_object('mandado', true, 'id', v_id, 'aparelhos', v);
end $$;

create function energia.cancelar() returns jsonb language plpgsql set search_path to '' as $$
declare n int; m int;
begin
  update energia.pedidos set status = 'cancelado', atualizado = now() where status = 'pendente';
  get diagnostics n = row_count;
  update energia.pedidos set status = 'cancelar', atualizado = now() where status = 'aceito' and acao in ('desligar','hibernar');
  get diagnostics m = row_count;
  return jsonb_build_object('cancelados_antes_de_comecar', n, 'cancelamento_enviado_ao_pc', m);
end $$;

create function energia.acompanhar(p_id uuid, p_segundos int default 45) returns jsonb language plpgsql set search_path to '' as $$
begin
  for i in 1..least(p_segundos, 50) loop
    exit when exists (select 1 from energia.pedidos where id = p_id and status not in ('pendente','aceito','cancelar'));
    perform pg_sleep(1);
  end loop;
  return (select jsonb_build_object('status', status, 'resultado', resultado, 'aparelhos', energia.ver()) from energia.pedidos where id = p_id);
end $$;

-- Usadas pelo celular, com o segredo dele / called by the phone, with its secret (pegar = take, responder = answer)
create function public.energia_pegar(p_chave text, p_estado text, p_pc boolean) returns jsonb
language plpgsql security definer set search_path to '' as $$
declare v_nome text; r jsonb;
begin
  update energia.aparelhos set visto = now(), estado = left(p_estado, 300)
   where nome = 'ponte' and chave_sha256 = encode(sha256(convert_to(p_chave, 'UTF8')), 'hex') returning nome into v_nome;
  if v_nome is null then raise exception 'chave invalida' using errcode = '28000'; end if;
  update energia.aparelhos set visto = case when p_pc then now() else visto end, estado = case when p_pc then 'ligado' else 'desligado' end
   where nome = 'pc';
  perform energia.arrumar();
  if p_pc then
    update energia.pedidos set status = 'concluida', resultado = 'O PC ligou e está no ar.', atualizado = now()
     where acao = 'ligar' and status in ('pendente','aceito');
  end if;
  if exists (select 1 from energia.pedidos where status = 'cancelar') then
    return jsonb_build_object('acao', 'cancelar');
  end if;
  update energia.pedidos p set status = 'aceito', atualizado = now()
   where p.id = (select id from energia.pedidos where status = 'pendente' order by criado limit 1 for update skip locked)
     and not exists (select 1 from energia.pedidos where status = 'aceito')
  returning jsonb_build_object('id', p.id, 'acao', p.acao, 'mac', (select mac from energia.aparelhos where nome = 'pc')) into r;
  return r;
end $$;

create function public.energia_responder(p_chave text, p_id uuid, p_status text, p_resultado text) returns void
language plpgsql security definer set search_path to '' as $$
begin
  if not exists (select 1 from energia.aparelhos where nome = 'ponte' and chave_sha256 = encode(sha256(convert_to(p_chave, 'UTF8')), 'hex')) then
    raise exception 'chave invalida' using errcode = '28000';
  end if;
  if p_status not in ('concluida','falhou','cancelado') then raise exception 'status invalido'; end if;
  update energia.pedidos set status = p_status, resultado = left(p_resultado, 500), atualizado = now()
   where id = p_id and status in ('aceito','cancelar');
end $$;

revoke all on all functions in schema energia from public, anon, authenticated;
revoke all on function public.energia_pegar(text, text, boolean), public.energia_responder(text, uuid, text, text) from public, authenticated;
grant execute on function public.energia_pegar(text, text, boolean), public.energia_responder(text, uuid, text, text) to anon;
