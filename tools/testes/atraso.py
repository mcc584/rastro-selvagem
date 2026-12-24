#!/usr/bin/env python3
"""Imita a internet entre o anfitrião e os amigos, para testar o jogo em rede em uma máquina só.

Os amigos entram pela porta daqui. Cada pacote segue para o anfitrião, e volta, com atraso, variação, perda e às vezes fora de ordem; de tempos em
tempos a conexão engasga, como acontece no Wi-Fi. No fim (SIGTERM), escreve quanto cada amigo gastou de internet.

Uso: atraso.py --ouve 24800 --anfitriao 24690 [--ida-volta 140] [--varia 30] [--perde 2] [--troca 1] [--soluco 0] [--semente 7] [--resumo arquivo]
"""
import argparse, heapq, json, random, selectors, signal, socket, time

CABECA = 28  # bytes de IP e UDP que cada pacote leva a mais


class Amigo:
    def __init__(self, endereco, anfitriao):
        self.endereco = endereco
        self.para_la = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.para_la.connect(("127.0.0.1", anfitriao))
        self.para_la.setblocking(False)
        self.ultimo = [0.0, 0.0]
        self.conta = {k: [0, 0] for k in ("pacotes", "bytes", "perdidos")}
        self.de = time.monotonic()
        self.ate = self.de


def opcoes():
    p = argparse.ArgumentParser(description="Imita a internet entre o anfitrião e os amigos.")
    p.add_argument("--ouve", type=int, default=24800)
    p.add_argument("--anfitriao", type=int, default=24690)
    p.add_argument("--ida-volta", type=float, default=140.0, help="ms")
    p.add_argument("--varia", type=float, default=30.0, help="ms")
    p.add_argument("--perde", type=float, default=2.0, help="por cento")
    p.add_argument("--troca", type=float, default=1.0, help="por cento de pacotes que podem passar na frente")
    p.add_argument("--soluco", type=float, default=0.0, help="ms que a conexão para, a cada 5 s")
    p.add_argument("--semente", type=int, default=7)
    p.add_argument("--resumo", default="")
    return p.parse_args()


def main():
    o = opcoes()
    sorte = random.Random(o.semente)
    porta = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    porta.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1 << 20)
    porta.bind(("127.0.0.1", o.ouve))
    porta.setblocking(False)
    olha = selectors.DefaultSelector()
    olha.register(porta, selectors.EVENT_READ, None)
    amigos, fila, n, vai = {}, [], 0, [True]
    signal.signal(signal.SIGTERM, lambda *_: vai.__setitem__(0, False))
    signal.signal(signal.SIGINT, lambda *_: vai.__setitem__(0, False))
    inicio = time.monotonic()

    def chega(agora, amigo, lado):
        """Hora em que o pacote chega do outro lado, ou nada quando ele se perde."""
        if sorte.random() * 100 < o.perde:
            amigo.conta["perdidos"][lado] += 1
            return None
        d = o.ida_volta / 2000 + (sorte.expovariate(1.0) * o.varia / 2000 if o.varia else 0.0)
        if o.soluco:
            fase = (agora - inicio) % 5.0 * 1000
            if fase < o.soluco:
                d += (o.soluco - fase) / 1000
        t = agora + d
        if sorte.random() * 100 >= o.troca:
            t = max(t, amigo.ultimo[lado])
        amigo.ultimo[lado] = max(amigo.ultimo[lado], t)
        return t

    print(f"ouvindo em {o.ouve}, anfitrião em {o.anfitriao}: ida e volta {o.ida_volta:g} ms, variação {o.varia:g} ms, perda {o.perde:g}%, soluço {o.soluco:g} ms", flush=True)
    while vai[0]:
        agora = time.monotonic()
        while fila and fila[0][0] <= agora:
            _, _, amigo, lado, dados = heapq.heappop(fila)
            try:
                if lado == 0:
                    amigo.para_la.send(dados)
                else:
                    porta.sendto(dados, amigo.endereco)
            except OSError:
                pass  # do outro lado ainda não há ninguém, ou já saiu
        espera = max(0.0, min(0.05, fila[0][0] - agora)) if fila else 0.05
        for chave, _ in olha.select(espera):
            for _ in range(200):
                try:
                    dados, de = chave.fileobj.recvfrom(65535)
                except OSError:
                    break
                agora = time.monotonic()
                if chave.data is None:
                    amigo, lado = amigos.get(de), 0
                    if amigo is None:
                        amigo = amigos[de] = Amigo(de, o.anfitriao)
                        olha.register(amigo.para_la, selectors.EVENT_READ, amigo)
                else:
                    amigo, lado = chave.data, 1
                amigo.ate = agora
                amigo.conta["pacotes"][lado] += 1
                amigo.conta["bytes"][lado] += len(dados) + CABECA
                t = chega(agora, amigo, lado)
                if t is not None:
                    n += 1
                    heapq.heappush(fila, (t, n, amigo, lado, dados))
    r = []
    for a in amigos.values():
        s = max(0.001, a.ate - a.de)
        r.append({"segundos": round(s, 1), "manda_kbps": round(a.conta["bytes"][0] * 8 / s / 1000, 1), "recebe_kbps": round(a.conta["bytes"][1] * 8 / s / 1000, 1),
                  "pacotes": a.conta["pacotes"], "perdidos": a.conta["perdidos"]})
    for i, x in enumerate(r, 1):
        print(f"amigo {i}: {x['segundos']:g} s, manda {x['manda_kbps']:g} kbit/s e recebe {x['recebe_kbps']:g} kbit/s; pacotes {x['pacotes']}, perdidos {x['perdidos']}", flush=True)
    if o.resumo:
        with open(o.resumo, "w", encoding="utf-8") as f:
            json.dump(r, f)


if __name__ == "__main__":
    main()
