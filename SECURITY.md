# Segurança / Security

## Português

**Achou uma falha? Não abra uma issue pública.** Na aba **Security** deste repositório, clique em **Report a vulnerability**. Só quem mantém o projeto vê o relato.

Conte o que acontece, como repetir e qual o impacto. Este é um projeto pessoal: vou ler e corrigir quando puder, sem prazo garantido. Só a versão mais recente recebe correções.

**Nunca publique**, nem em issue nem em print:
- `config.json` ou qualquer arquivo da pasta `~/energia` do celular
- a chave `secret` ou `service_role` do Supabase

**Se uma chave vazou:** no Termux, apague a pasta com `rm -r ~/energia` e rode o `instalar.sh` de novo. Depois, rode os dois arquivos gerados no Supabase e no PC. As chaves antigas deixam de funcionar. Se foi a `secret` ou a `service_role`, troque-a no painel do Supabase.

## English

**Found a vulnerability? Please do not open a public issue.** In this repository's **Security** tab, click **Report a vulnerability**. Only the maintainer sees it.

Describe what happens, how to reproduce it and the impact. This is a personal project: I will read and fix reports when I can, with no guaranteed timeline. Only the latest version gets fixes.

**Never post**, in an issue or a screenshot:
- `config.json` or any file from the phone's `~/energia` folder
- the Supabase `secret` or `service_role` key

**If a key leaked:** in Termux, delete the folder with `rm -r ~/energia` and run `instalar.sh` again. Then run the two generated files in Supabase and on the PC. The old keys stop working. If it was the `secret` or `service_role` key, rotate it in the Supabase dashboard.
