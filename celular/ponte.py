# Ponte: consulta a fila do Claude e liga, desliga ou hiberna o PC pela rede de casa.
# Bridge: polls the queue and turns the PC on (Wake-on-LAN), off or into hibernation (SSH) over the home network.
# Ligar = Wake-on-LAN. Desligar, hibernar e cancelar = SSH, com uma chave para cada ordem; o PC so aceita essas tres.
import json, os, re, socket, subprocess, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

PASTA = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(PASTA, "config.json")) as _f:
    _c = json.load(_f)
URL, APIKEY, CHAVE, USUARIO = _c["url"], _c["apikey"], _c["chave"], _c["usuario"]
EN = _c.get("idioma") == "en"
PORTA = int(os.environ.get("ENERGIA_PORTA", "22"))
PAUSA = 10
AVISO = 45  # segundos em que ainda da para cancelar / seconds left to cancel
SEM_REDE = int(os.environ.get("ENERGIA_SEM_REDE", "180"))  # segundos sem rede ate reiniciar o Wi-Fi / seconds offline before restarting Wi-Fi
INSISTIR = 150  # segundos repetindo o sinal de ligar / seconds repeating the wake packet


def t(pt, en):
    return en if EN else pt


def diga(*a):
    print(time.strftime("%d/%m %H:%M:%S"), *a, flush=True)


def chamar(funcao, corpo):
    req = urllib.request.Request(f"{URL}/rest/v1/rpc/{funcao}", data=json.dumps(corpo).encode(),
                                 headers={"apikey": APIKEY, "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=15) as r:
        texto = r.read().decode()
    return json.loads(texto) if texto.strip() else None


def meu_ip():
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("10.255.255.255", 9))
            return s.getsockname()[0]
    except OSError:
        return ""


def eh_o_pc(ip, espera=2.0):
    """O PC e quem responde como OpenSSH do Windows. / The PC is whoever answers as OpenSSH for Windows."""
    if not ip:
        return False
    try:
        with socket.create_connection((ip, PORTA), timeout=espera) as s:
            s.settimeout(espera)
            return b"for_Windows" in s.recv(255)
    except OSError:
        return False


class PC:
    def __init__(self):
        self.arq = os.path.join(PASTA, "ip.txt")
        self.ip = open(self.arq).read().strip() if os.path.exists(self.arq) else ""
        self.falhas, self.procura, self.no_ar = 0, 0.0, False

    def ligado(self):
        if eh_o_pc(self.ip):
            self.falhas, self.no_ar = 0, True
            return True
        self.falhas += 1
        # O roteador pode ter dado outro endereco ao PC: procura na rede, no maximo a cada 60 s / the PC may have a new address: scan the LAN
        if self.falhas >= 2 and time.time() - self.procura > 60:
            self.procura = time.time()
            base = meu_ip().rpartition(".")[0]
            if base:
                ips = [f"{base}.{n}" for n in range(1, 255)]
                with ThreadPoolExecutor(64) as grupo:
                    achou = [ip for ip, ok in zip(ips, grupo.map(lambda i: eh_o_pc(i, 1.5), ips)) if ok]
                if achou:
                    self.ip = achou[0]
                    with open(self.arq, "w") as f:
                        f.write(self.ip)
                    self.falhas, self.no_ar = 0, True
                    return True
        if self.falhas >= 2:  # uma falha isolada nao conta como desligado / a single miss is not "off"
            self.no_ar = False
        return self.no_ar

    def mandar(self, ordem):
        r = subprocess.run(
            ["ssh", "-i", os.path.join(PASTA, ordem), "-p", str(PORTA), "-T", "-n", "-F", "none",
             "-o", "BatchMode=yes", "-o", "IdentitiesOnly=yes", "-o", "ConnectTimeout=8",
             "-o", "StrictHostKeyChecking=accept-new", "-o", "HostKeyAlias=meu-pc",
             "-o", "UserKnownHostsFile=" + os.path.join(PASTA, "pc_conhecido"),
             f"{USUARIO}@{self.ip}", ordem],
            capture_output=True, text=True, errors="replace", timeout=40)
        linhas = (r.stderr or r.stdout).strip().splitlines()
        return r.returncode == 0, (linhas[-1][:200] if linhas else f"codigo {r.returncode}")


def wifi(ligar):
    """Usa o app Termux:API; False se ele nao responder. / Uses the Termux:API app; False if it does not answer."""
    try:
        return subprocess.run(["termux-wifi-enable", "true" if ligar else "false"],
                              capture_output=True, timeout=20).returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False


def reiniciar_wifi():
    diga(t("sem rede: reiniciando o Wi-Fi", "offline: restarting Wi-Fi"))
    if not wifi(True):  # se nem ligar funciona, nao arrisca desligar / if "on" fails, never try "off"
        return diga(t("o Termux:API nao respondeu", "Termux:API did not answer"))
    wifi(False)
    time.sleep(5)
    for _ in range(5):  # nunca deixar o Wi-Fi desligado / never leave Wi-Fi off
        if wifi(True):
            break
        time.sleep(5)
    time.sleep(15)


def acordar(mac, voltas=5):
    mac = re.sub(r"[^0-9A-Fa-f]", "", mac)
    pacote = b"\xff" * 6 + bytes.fromhex(mac) * 16
    destinos = ["255.255.255.255"]
    if meu_ip():
        destinos.append(meu_ip().rpartition(".")[0] + ".255")
    enviados = 0
    for _ in range(voltas):
        for destino in destinos:
            for porta in (9, 7):
                try:
                    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
                        s.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
                        s.sendto(pacote, (destino, porta))
                    enviados += 1
                except OSError:
                    pass
        time.sleep(2)
    return enviados


def consultar(pc, texto=""):
    return chamar("energia_pegar", {"p_chave": CHAVE, "p_pc": pc.ligado(),
                                    "p_estado": f"IP {meu_ip() or 'sem rede'}; PC em {pc.ip}{texto}"})


def responder(pedido, status, texto):
    diga(pedido["acao"], "->", status, "-", texto)
    for _ in range(5):
        try:
            return chamar("energia_responder", {"p_chave": CHAVE, "p_id": pedido["id"], "p_status": status, "p_resultado": texto})
        except Exception:
            time.sleep(3)


def cancelou(pc, segundos):
    fim = time.time() + segundos
    while time.time() < fim:
        time.sleep(4)
        try:
            r = consultar(pc, "; contagem para desligar")
            if r and r.get("acao") == "cancelar":
                return True
        except Exception:
            pass
    return False


def apagar(pc, pedido):
    acao = pedido["acao"]
    if acao == "desligar":  # o Windows avisa e conta 60 s / Windows warns and counts 60 s
        ok, erro = pc.mandar("desligar")
        if not ok:
            return responder(pedido, "falhou", t("O PC recusou o pedido: ", "The PC refused the request: ") + erro)
    if cancelou(pc, AVISO):
        if acao == "desligar":
            ok, erro = pc.mandar("cancelar")
            if not ok:
                return responder(pedido, "falhou", t("Nao consegui cancelar: ", "Could not cancel: ") + erro)
        return responder(pedido, "cancelado", t("Cancelado a tempo.", "Cancelled in time."))
    if acao == "hibernar":
        try:
            pc.mandar("hibernar")  # a conexao pode cair no meio: vale o PC sumir da rede / what counts is the PC leaving the network
        except subprocess.TimeoutExpired:
            pass
    fim = time.time() + 180
    while time.time() < fim:
        time.sleep(5)
        try:
            consultar(pc, "; esperando o PC apagar")
        except Exception:
            pass
        if not pc.no_ar:
            return responder(pedido, "concluida", t("O PC saiu do ar.", "The PC is off the network."))
    responder(pedido, "falhou", t("O PC aceitou o pedido, mas continua ligado.", "The PC accepted the request but is still on."))


def main():
    pc, conectado = PC(), None
    ultimo, espera = time.time(), SEM_REDE  # ultimo contato com a fila / last contact with the queue
    mac, insistir_ate = "", 0.0
    while True:
        try:
            r = consultar(pc)
            ultimo, espera = time.time(), SEM_REDE
            if conectado is not True:
                diga(t("conectado. PC", "connected. PC is"), t("ligado", "on") if pc.no_ar else t("desligado", "off"))
                conectado = True
            if r and r.get("acao") == "ligar":
                mac, insistir_ate = r["mac"], time.time() + INSISTIR
                n = acordar(mac)
                diga(t("sinal para ligar o PC enviado", "wake packet sent"))
                if not n:
                    responder(r, "falhou", t("O celular nao conseguiu enviar o sinal na rede.", "The phone could not send the wake packet."))
            elif r and r.get("acao") in ("desligar", "hibernar"):
                insistir_ate = 0.0
                apagar(pc, r)
                ultimo = time.time()
            elif time.time() < insistir_ate:
                if pc.no_ar:
                    insistir_ate = 0.0
                else:
                    acordar(mac, 1)
        except Exception as e:
            if conectado is not False:
                diga(t("sem conexao, tentando de novo:", "no connection, trying again:"), type(e).__name__)
                conectado = False
            if time.time() - ultimo > espera:
                reiniciar_wifi()
                espera = time.time() - ultimo + min(SEM_REDE * 3, 600)  # proxima tentativa mais espacada / back off
        time.sleep(PAUSA)


if __name__ == "__main__":
    main()
