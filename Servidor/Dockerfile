# Servidor de voz do Traça: a Canora Portuguese, só com processador (sem placa de vídeo).
FROM python:3.12-slim

# espeak-ng faz a pronúncia; ffmpeg comprime o áudio. Os dois rodam só aqui no servidor.
RUN apt-get update && apt-get install -y --no-install-recommends espeak-ng ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
RUN pip install --no-cache-dir torch==2.15.0 --index-url https://download.pytorch.org/whl/cpu
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY baixar_modelo.py .
RUN python baixar_modelo.py /app/modelo

COPY app.py .
ENV PORT=8080
CMD exec uvicorn app:app --host 0.0.0.0 --port ${PORT} --workers 1
