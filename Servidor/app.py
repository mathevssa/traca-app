"""Servidor de voz do Traça (Atlas, objeto Narração, atributo Voz).

Recebe o texto de um trecho e devolve o áudio narrado pela Canora Portuguese,
com o momento em que cada palavra começa, para o texto acompanhar a voz no app.

POST /narrar   {"texto": "...", "voz": "beatriz" | "rafael"}
               -> {"formato": "m4a", "audio": base64, "duracao": s,
                   "marcas": [{"local": n, "tamanho": n, "inicio": s}, ...]}
               "local" e "tamanho" contam em unidades UTF-16 dentro de "texto",
               como o NSString do app.
GET  /saude    -> {"ok": true}

A chave do app vem da variável TRACA_CHAVE_VOZ, nunca do código.
"""
import base64
import hmac
import importlib.util
import os
import re
import subprocess
import tempfile
import threading
from pathlib import Path

import numpy as np
import soundfile as sf
import torch
from fastapi import FastAPI, Header, HTTPException
from kokoro import KModel
from pydantic import BaseModel, Field

MODELO = Path(os.environ.get("TRACA_MODELO", Path(__file__).parent / "modelo"))
CHAVE = os.environ.get("TRACA_CHAVE_VOZ", "")
VOZES = ("beatriz", "rafael")
TAXA = 24000
MAX_FONEMAS = 480          # a Canora pede no máximo ~500 fonemas por chamada
MAX_CARACTERES = 20000     # um trecho de 5 minutos tem ~4.700; folga para parágrafos longos

torch.set_num_threads(int(os.environ.get("TRACA_THREADS", os.cpu_count() or 2)))

_spec = importlib.util.spec_from_file_location("g2p_pt", MODELO / "g2p_pt.py")
_g2p_mod = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_g2p_mod)
g2p = _g2p_mod.PortugueseG2P()
modelo = KModel(repo_id="hexgrad/Kokoro-82M", config=str(MODELO / "config.json"),
                model=str(MODELO / "canora-portuguese.pth")).eval()
pacotes = {v: torch.load(MODELO / f"voices/{v}.pt", weights_only=True) for v in VOZES}
_trava = threading.Lock()   # um trecho por vez usa todos os núcleos

app = FastAPI(title="Traça · voz")
PALAVRA = re.compile(r"[\w]+(?:[-'’][\w]+)*")


class Pedido(BaseModel):
    texto: str = Field(min_length=1, max_length=MAX_CARACTERES)
    voz: str


def _utf16(texto: str):
    """Posição UTF-16 de cada caractere do texto (mais uma no fim)."""
    pos = [0]
    for c in texto:
        pos.append(pos[-1] + (2 if ord(c) > 0xFFFF else 1))
    return pos


def _pedacos(texto: str):
    """Corta o texto em frases (e frases longas em partes), guardando onde cada uma começa."""
    for linha in re.finditer(r"[^\n]+", texto):
        for frase in re.finditer(r"\S.*?(?:[.!?…]+[\"”’)»]*(?=\s|$)|$)", linha.group()):
            ini = linha.start() + frase.start()
            yield from _dividir(frase.group().rstrip(), ini)


def _dividir(frase: str, ini: int):
    if not frase.strip():
        return
    if len(g2p(frase)[0]) <= MAX_FONEMAS:
        yield frase, ini
        return
    partes = list(re.finditer(r"[^,;:—]+[,;:—]*\s*", frase))
    if len(partes) <= 1:  # sem vírgula: corta por palavras
        partes = list(re.finditer(r"(?:\S+\s*){1,40}", frase))
    atual, comeco = "", None
    for p in partes:
        teste = atual + p.group()
        if atual and len(g2p(teste.strip())[0]) > MAX_FONEMAS:
            yield atual.rstrip(), ini + comeco
            atual, comeco = p.group(), p.start()
        else:
            if comeco is None:
                comeco = p.start()
            atual = teste
    if atual.strip():
        yield atual.rstrip(), ini + comeco


def _narrar_frase(frase: str, pacote):
    fonemas, _ = g2p(frase)
    if not fonemas.strip():
        return np.zeros(0, dtype=np.float32), []
    with torch.no_grad():
        saida = modelo(fonemas, pacote[min(len(fonemas), 510) - 1], 1.0, return_output=True)
    audio = saida.audio.numpy()
    dur = saida.pred_dur.numpy()
    por_unidade = len(audio) / dur.sum()
    comecos = np.concatenate([[0], np.cumsum(dur)])[:-1]
    # Cada palavra falada é um grupo de fonemas entre espaços; o token 0 é o silêncio do começo.
    grupos, atual = [], []
    for i, c in enumerate(fonemas):
        if c == " ":
            if atual:
                grupos.append(atual)
                atual = []
        else:
            atual.append(i + 1)
    if atual:
        grupos.append(atual)
    grupos = [g for g in grupos if any(fonemas[i - 1].isalpha() or fonemas[i - 1] in "ˈˌ" for i in g)]
    palavras = list(PALAVRA.finditer(frase))
    if len(grupos) == len(palavras):
        tempos = [comecos[g[0]] * por_unidade / TAXA for g in grupos]
    else:
        # A pronúncia não casou palavra por palavra (número por extenso, sigla):
        # reparte o tempo da frase pelo tamanho das palavras.
        fala = comecos[1] if len(comecos) > 1 else 0
        total = len(audio) / TAXA
        inicio = fala * por_unidade / TAXA
        pesos = np.array([len(p.group()) + 1 for p in palavras], dtype=float)
        acum = np.concatenate([[0], np.cumsum(pesos)])[:-1] / max(pesos.sum(), 1)
        tempos = list(inicio + acum * (total - inicio) * 0.92)
    return audio, list(zip(palavras, tempos))


def _m4a(audio: np.ndarray) -> bytes:
    with tempfile.TemporaryDirectory() as d:
        wav, m4a = Path(d) / "a.wav", Path(d) / "a.m4a"
        sf.write(wav, audio, TAXA)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(wav), "-ac", "1",
                        "-c:a", "aac", "-b:a", "64k", "-movflags", "+faststart", str(m4a)], check=True)
        return m4a.read_bytes()


@app.get("/saude")
def saude():
    return {"ok": True}


@app.post("/narrar")
def narrar(pedido: Pedido, authorization: str = Header(default="")):
    if not CHAVE or not hmac.compare_digest(authorization, f"Bearer {CHAVE}"):
        raise HTTPException(status_code=401, detail="chave inválida")
    if pedido.voz not in VOZES:
        raise HTTPException(status_code=400, detail="voz desconhecida")
    texto, pacote, u16 = pedido.texto, pacotes[pedido.voz], _utf16(pedido.texto)
    blocos, marcas, posicao = [], [], 0
    with _trava:
        for frase, ini in _pedacos(texto):
            audio, palavras = _narrar_frase(frase, pacote)
            for p, t in palavras:
                a, b = ini + p.start(), ini + p.end()
                marcas.append({"local": u16[a], "tamanho": u16[b] - u16[a],
                               "inicio": round(posicao / TAXA + float(t), 3)})
            blocos.append(audio)
            posicao += len(audio)
    if not blocos:
        raise HTTPException(status_code=400, detail="texto sem palavras")
    audio = np.concatenate(blocos)
    return {"formato": "m4a", "audio": base64.b64encode(_m4a(audio)).decode(),
            "duracao": round(len(audio) / TAXA, 3), "marcas": marcas}
