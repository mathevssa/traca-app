# Servidor de voz do Traça

Gera a narração dos trechos com a **Canora Portuguese** (EmpirioLabs, licença Apache 2.0), vozes Beatriz e Rafael, e devolve o momento em que cada palavra começa, para o texto acompanhar a voz no app. A regra está no Atlas, objeto Narração.

- Roda só com processador, sem placa de vídeo.
- O modelo é baixado numa versão fixa na hora de montar o servidor (`baixar_modelo.py`). Ele não fica no Git.
- A pronúncia usa o programa espeak-ng (licença GPL). Por isso ele roda só aqui no servidor e nunca vai dentro do app.

## O que ele responde

- `GET /saude` → `{"ok": true}`
- `POST /narrar` com o cabeçalho `Authorization: Bearer <chave>` e o corpo `{"texto": "...", "voz": "beatriz"}` → o áudio em M4A (base64), a duração e as marcas de cada palavra (`local` e `tamanho` em unidades UTF-16 do texto enviado, `inicio` em segundos).

## Chave

A chave que o app usa vem da variável de ambiente `TRACA_CHAVE_VOZ`, guardada no cofre da hospedagem. Nunca no código. É provisória: quando o login de verdade chegar (Fase 3), o servidor passa a conferir a conta do leitor.

## Rodar no Mac

```bash
pip install torch==2.15.0 -r requirements.txt   # e: brew install espeak-ng ffmpeg
python baixar_modelo.py modelo
TRACA_CHAVE_VOZ=uma-chave-de-teste uvicorn app:app --port 8765
```

## Variáveis

| Variável | Para quê |
|---|---|
| `TRACA_CHAVE_VOZ` | Chave que o app manda. Sem ela, o servidor recusa tudo. |
| `TRACA_NUCLEOS` | Quantas frases são narradas ao mesmo tempo, uma por núcleo, cada uma com sua cópia do modelo. Padrão: todos os núcleos. |
| `TRACA_MODELO` | Pasta do modelo. Padrão: `modelo/` ao lado do `app.py`. |
