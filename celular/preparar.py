"""Cria as chaves no celular e gera os dois arquivos para o Supabase e o PC (sem segredos).

Creates the keys on the phone and writes the two files for Supabase and the PC (no secrets in them)."""
import hashlib, json, os, re, secrets, subprocess, sys

pasta, url, apikey, usuario, mac, modelo, idioma = sys.argv[1:8]


def sair(pt, en):
    sys.exit(en if idioma == "en" else pt)


url, apikey, usuario = url.strip().rstrip("/"), apikey.strip(), usuario.strip().lower()
mac = re.sub(r"[^0-9A-F]", "", mac.upper())

if not re.fullmatch(r"https://[a-z0-9]+\.supabase\.co", url):
    sair("URL invalida. Use o formato https://xxxx.supabase.co", "Invalid URL. Use https://xxxx.supabase.co")
if not re.fullmatch(r"sb_publishable_[\w-]+", apikey):
    sair("Use a chave publicavel, que comeca com sb_publishable_. Nunca a secret nem a service_role.",
         "Use the publishable key, which starts with sb_publishable_. Never the secret or service_role key.")
if not re.fullmatch(r"[^\\/:*?\"<>|@\s'-][^\\/:*?\"<>|@']{0,63}", usuario):
    sair("Nome de usuario do Windows invalido.", "Invalid Windows user name.")
if len(mac) != 12:
    sair("Endereco MAC invalido. Sao 12 digitos, como AA-BB-CC-DD-EE-FF.",
         "Invalid MAC address. It has 12 digits, like AA-BB-CC-DD-EE-FF.")
mac = "-".join(mac[i:i + 2] for i in range(0, 12, 2))

publicas = {}
for ordem in ("desligar", "hibernar", "cancelar"):
    arq = os.path.join(pasta, ordem)
    if not os.path.exists(arq):
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", ordem, "-f", arq], check=True)
    with open(arq + ".pub") as f:
        publicas[ordem] = f.read().split()[1]

chave = secrets.token_hex(32)
with open(modelo, encoding="utf-8") as f:
    ps1 = f.read()
for ordem, pub in publicas.items():
    ps1 = ps1.replace(f"@@{ordem.upper()}@@", pub)
with open(os.path.join(pasta, "2-configurar-pc.ps1"), "w") as f:
    f.write(ps1.replace("@@MAC@@", mac))
with open(os.path.join(pasta, "1-registrar.sql"), "w") as f:
    f.write(f"""-- Rode no SQL Editor do Supabase, depois do esquema.sql. O segredo do celular nao aparece aqui, so o resumo dele.
-- Run in the Supabase SQL Editor, after esquema.sql. Only the hash of the phone's secret is here.
insert into energia.aparelhos (nome, chave_sha256) values ('ponte', '{hashlib.sha256(chave.encode()).hexdigest()}')
  on conflict (nome) do update set chave_sha256 = excluded.chave_sha256;
insert into energia.aparelhos (nome, mac) values ('pc', '{mac}')
  on conflict (nome) do update set mac = excluded.mac;
""")
with open(os.path.join(pasta, "config.json"), "w") as f:  # por ultimo: marca que terminou / last: marks setup as done
    json.dump({"url": url, "apikey": apikey, "chave": chave, "usuario": usuario, "idioma": idioma}, f)
