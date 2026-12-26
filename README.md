# Ligar e desligar o PC pelo Claude, com um Android velho

**Português** | [English](README.en.md)

Diga **"liga meu PC"** ou **"desliga meu PC"** ao Claude, de qualquer lugar. Um celular Android parado em casa faz a ponte: acorda o PC com Wake-on-LAN e o desliga por SSH. Não abre portas no roteador e não instala nenhum programa próprio no PC.

## Como funciona

```
Você → Claude → fila no Supabase ← celular em casa (consulta a cada 10 s)
                                      ├─ ligar: sinal de Wake-on-LAN → placa de rede do PC
                                      └─ desligar: SSH, com uma chave que só faz isso → Windows
```

Um PC desligado não recebe nada da internet. Por isso é preciso algum aparelho sempre ligado na mesma rede. O celular só faz conexões de saída, então funciona mesmo quando o provedor usa CGNAT.

## Do que você precisa

- PC com Windows 10 ou 11, ligado por **cabo de rede**, com placa-mãe que aceite Wake-on-LAN
- Android 7 ou mais novo, em bom estado, no Wi-Fi da mesma rede
- Conta gratuita no [Supabase](https://supabase.com)
- Claude com o conector do Supabase

## Instalação

### 1. Supabase
Crie um projeto e rode [`supabase/esquema.sql`](supabase/esquema.sql) no SQL Editor.

### 2. Celular
1. Instale pelo [F-Droid](https://f-droid.org) os apps **Termux**, **Termux:Boot** e **Termux:API**. Os três precisam vir do mesmo lugar. Abra o Termux:Boot e o Termux:API uma vez.
2. Tire os três da economia de bateria.
3. No Termux, rode `termux-setup-storage`, aceite a permissão, baixe este repositório e rode:

```
pkg install -y git
git clone https://github.com/PartsPants/ligar-pc-com-claude
bash ligar-pc-com-claude/celular/instalar.sh pt
```

Ele pede a URL e a chave **publicável** do Supabase, seu usuário do Windows e o endereço MAC do PC (no Windows, rode `getmac /v` e use o da placa com fio). As chaves são criadas no próprio celular. Em `Downloads/energia-pc` ficam dois arquivos sem segredos, para os próximos passos.

### 3. Registrar o celular
Rode o `1-registrar.sql` gerado no SQL Editor do Supabase.

### 4. PC
1. Instale o Servidor OpenSSH em **Configurações > Sistema > Recursos opcionais**. Se o Windows não achar os arquivos, use o instalador `.msi` da Microsoft em [Win32-OpenSSH](https://github.com/PowerShell/Win32-OpenSSH/releases) e confira se o editor é Microsoft Corporation.
2. Leia o `2-configurar-pc.ps1` gerado, copie o conteúdo, cole no **Terminal (Administrador)** e aperte Enter. Deve terminar com `PRONTO`.
3. Na BIOS, ative o Wake-on-LAN (procure por "PME", "Wake" ou "Power On By PCI-E") e desative "ErP". Para entrar na BIOS pelo Windows: `shutdown /r /fw /t 0`.

Para desfazer, use [`pc/desfazer.ps1`](pc/desfazer.ps1).

### 5. Claude
Troque `SEU_PROJETO` em [`skill/energia-do-pc/SKILL.md`](skill/energia-do-pc/SKILL.md) pelo código do seu projeto e adicione a skill ao Claude.

## Teste antes de confiar

Faça estes testes em casa. Foi neles que os problemas apareceram.

- [ ] Pedir para desligar e cancelar durante a contagem
- [ ] Desligar e ligar de volta
- [ ] Reiniciar o celular **sem desbloquear a tela**
- [ ] Cortar a energia do PC, do modem, do roteador e do carregador, e religar tudo junto
- [ ] Deixar o celular parado por horas, com a tela apagada

## Problemas que encontramos

| Problema | Solução |
|---|---|
| O celular reinicia e pede senha antes de carregar (Samsung antigo) | Desativar **Inicialização segura** em Biometria e segurança |
| O PC não acorda depois de faltar luz | Na BIOS, **Restore AC Power Loss** em **Power On**: ele liga sozinho quando a energia volta |
| O celular não volta ao Wi-Fi com a tela apagada | O programa reinicia o Wi-Fi sozinho, usando o Termux:API |
| O Play Protect barra o Termux | Instalar por `adb`, conferindo antes se o arquivo é o original do F-Droid |
| O PC e o celular não se enxergam | Os dois precisam estar no mesmo roteador, não um no modem e outro no roteador |
| "Desligar" pelo menu Iniciar impede o Wake-on-LAN | O script desativa a Inicialização Rápida |

Uma tentativa anterior usava um programa em PowerShell no PC, que consultava a fila como serviço. O antivírus o tratou como backdoor, com razão: o comportamento é o mesmo. Por isso o PC usa só o OpenSSH da Microsoft.

## Segurança

- **O que o PC aceita:** só chaves, sem senha. Cada chave executa um único comando fixo (`shutdown /s /t 60`, `/h` ou `/a`), sem terminal, túnel ou cópia de arquivos.
- **Atenção se você já usa SSH nesse PC:** o script substitui o `sshd_config` e o `administrators_authorized_keys`. A versão anterior fica salva com o final `.antes`.
- **Firewall:** a porta 22 só aceita a rede local. Não abra essa porta no roteador.
- **Segredos:** ficam em `~/energia`, no celular. O Supabase guarda só o resumo (SHA-256) do segredo. Nunca use a chave `secret` nem a `service_role`.
- **Quem pode desligar o PC:** quem tiver acesso ao seu projeto no Supabase, à sua conta do Claude ou ao celular. Nenhum deles ganha acesso aos seus arquivos por este sistema.
- **Desligar fecha os programas à força** depois de 60 segundos. O que não estiver salvo se perde.
- **Bateria:** não deixe carregando sozinho um celular inchado, quebrado ou que esquente. Sem um aparelho em bom estado, prefira um Raspberry Pi.

## Limites

- Depois de ligar, o PC para na tela de login. Programas só abrem quando alguém entrar.
- O Supabase gratuito pausa projetos sem uso. O celular, consultando a fila, deve evitar isso.
- Testado em uma única casa: placa BIOSTAR H410MH, Windows 11, Galaxy Note 9 com Android 10. O instalador com chaves geradas no celular foi testado em simulação, ainda não em um aparelho real.

## Projetos parecidos

- [Wake-on-LAN-Bot](https://github.com/Plus98ir/Wake-on-LAN-Bot) e [android-wol-gateway](https://github.com/sisig0at/android-wol-gateway): Android com Termux, por bot do Telegram
- [wolgate](https://github.com/linusaltacc/wolgate): ESP8266 e Cloudflare Worker
- [workstation-remote-mcp](https://github.com/mpandudc/workstation-remote-mcp): servidor MCP com Wake-on-LAN e desligamento

A diferença daqui é pedir direto ao Claude, sem bot nem servidor próprio, e desligar sem instalar um agente no PC.

## Contribua

Funcionou em outro aparelho, ou não funcionou? Conte em uma [issue](https://github.com/PartsPants/ligar-pc-com-claude/issues/new/choose). Veja também [como contribuir](CONTRIBUTING.md) e o [código de conduta](CODE_OF_CONDUCT.md). Falhas de segurança seguem a [política de segurança](SECURITY.md), nunca uma issue pública.

## Licença

[MIT](LICENSE). Feito com ajuda do Claude. Use por sua conta e risco.
