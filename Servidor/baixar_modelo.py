"""Baixa a Canora Portuguese numa versão fixa, para o servidor nunca mudar de voz sem querer.
Roda uma vez, na hora de montar o servidor (veja o Dockerfile)."""
import sys
from huggingface_hub import hf_hub_download

REPO = "empiriolabsai/canora-portuguese"
VERSAO = "31b9c7c904c196c84c530df7d3211e64dc8cd4b4"  # versão ouvida e aprovada em 08/12/2026
ARQUIVOS = ["canora-portuguese.pth", "config.json", "g2p_pt.py",
            "voices/beatriz.pt", "voices/rafael.pt", "LICENSE", "NOTICE"]

destino = sys.argv[1] if len(sys.argv) > 1 else "modelo"
for f in ARQUIVOS:
    print(hf_hub_download(REPO, f, revision=VERSAO, local_dir=destino))
