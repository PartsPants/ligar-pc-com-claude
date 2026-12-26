#!/data/data/com.termux/files/usr/bin/bash
# Transforma este celular na ponte que liga e desliga o PC. Rode no Termux, no Wi-Fi de casa.
# As chaves sao criadas aqui, e as partes secretas nunca saem do celular. Rodar de novo so atualiza o programa.
# Turns this phone into the bridge that powers the PC on and off. Run in Termux, on your home Wi-Fi.
# Keys are created here and the secret parts never leave the phone. Running it again only updates the program.
# Uso / usage: bash instalar.sh [pt|en]
set -e
AQUI="$(cd "$(dirname "$0")" && pwd)"
D="$HOME/energia"; umask 077
precisa() { command -v "$1" >/dev/null 2>&1; }
IDIOMA="${1:-}"
[ -n "$IDIOMA" ] || { [ -f "$D/config.json" ] && grep -q '"idioma": "en"' "$D/config.json" && IDIOMA=en; } || true
[ -n "$IDIOMA" ] || [ -f "$D/config.json" ] || { echo "Idioma / language? (pt/en)"; read -r IDIOMA; }
[ "$IDIOMA" = en ] || IDIOMA=pt
t() { if [ "$IDIOMA" = en ]; then echo "$2"; else echo "$1"; fi; }
if ! precisa python || ! precisa ssh-keygen || ! precisa termux-wifi-enable; then
  yes | pkg update || true
  pkg install -y python openssh termux-api
fi
mkdir -p "$D" "$HOME/.termux/boot"
cp "$AQUI/ponte.py" "$D/ponte.py"
if [ ! -f "$D/config.json" ]; then
  t "URL do projeto no Supabase (https://xxxx.supabase.co):" "Supabase project URL (https://xxxx.supabase.co):"; read -r URL
  t "Chave publicavel do Supabase (sb_publishable_...). NUNCA use a secret nem a service_role:" "Supabase publishable key (sb_publishable_...). NEVER the secret or service_role key:"; read -r APIKEY
  t "Nome de usuario do Windows (o da pasta em C:/Users):" "Windows user name (the folder name in C:/Users):"; read -r USUARIO
  t "Endereco MAC da placa de rede com fio do PC (AA-BB-CC-DD-EE-FF):" "MAC address of the PC's wired network card (AA-BB-CC-DD-EE-FF):"; read -r MAC
  python "$AQUI/preparar.py" "$D" "$URL" "$APIKEY" "$USUARIO" "$MAC" "$AQUI/../pc/configurar-pc.modelo.ps1" "$IDIOMA"
  SAIDA="$D"
  if [ -d "$HOME/storage/downloads" ]; then
    SAIDA="$HOME/storage/downloads/energia-pc"; mkdir -p "$SAIDA"
    cp "$D/1-registrar.sql" "$D/2-configurar-pc.ps1" "$SAIDA/"
  fi
  t "Arquivos prontos em $SAIDA: 1-registrar.sql e 2-configurar-pc.ps1. Eles nao contem segredos." "Files ready in $SAIDA: 1-registrar.sql and 2-configurar-pc.ps1. They hold no secrets."
fi
if timeout 20 termux-wifi-enable true >/dev/null 2>&1; then echo "Termux:API: OK"
else t "Termux:API: NAO RESPONDEU. Instale o app Termux:API do F-Droid, abra uma vez e rode de novo." "Termux:API: NO ANSWER. Install the Termux:API app from F-Droid, open it once and run this again."; fi
cat > "$D/rodar.sh" <<'FIM'
termux-wake-lock 2>/dev/null || true
while true; do python "$HOME/energia/ponte.py" 2>&1 | tee "$HOME/energia/registro.txt"; sleep 10; done
FIM
# Abre sozinho quando o celular reinicia (precisa do Termux:Boot aberto uma vez) / starts on boot (open Termux:Boot once)
printf '#!/data/data/com.termux/files/usr/bin/sh\nexec bash "$HOME/energia/rodar.sh"\n' > "$HOME/.termux/boot/energia"
chmod +x "$HOME/.termux/boot/energia"
pkill -f energia/rodar.sh 2>/dev/null || true
pkill -f energia/ponte.py 2>/dev/null || true
t "Pronto. Deixe o celular na tomada e no Wi-Fi de casa." "Done. Keep the phone plugged in and on your home Wi-Fi."
exec bash "$D/rodar.sh"
