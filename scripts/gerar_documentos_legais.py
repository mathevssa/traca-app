"""Gera as páginas públicas dos documentos legais a partir do Atlas.

Uso: python3 scripts/gerar_documentos_legais.py ../atlas-traca-app/legal docs
"""
import html
import pathlib
import re
import sys
import unicodedata

atlas, saida = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
PAGINAS = {
    "politica-de-privacidade.md": ("privacidade", "Política de Privacidade"),
    "termos-de-uso.md": ("termos", "Termos de Uso"),
}

ICONE = """<svg viewBox="0 0 100 100" aria-hidden="true"><rect width="100" height="100" rx="22.5" fill="#D9541E"/>
<path d="M14 77 Q32 67 50 77 Q68 67 86 77 M28 58 L28 48 M39 60 L39 36 M50 62 L50 23 M61 60 L61 34 M72 58 L72 46" fill="none" stroke="#FFF1E3" stroke-width="8.5" stroke-linecap="round"/></svg>"""


ICONE_PRINCIPAL = ICONE.replace('fill="#D9541E"', 'fill="#FFF1E3"').replace('stroke="#FFF1E3"', 'stroke="#D9541E"')

# As cinco barras do ícone, grandes, como desenho de fundo da capa.
BARRAS = """<svg class="barras" viewBox="20 18 60 50" aria-hidden="true"><path d="M28 58 L28 48 M39 60 L39 36 M50 62 L50 23 M61 60 L61 34 M72 58 L72 46" fill="none" stroke="#FFF1E3" stroke-width="7" stroke-linecap="round"/></svg>"""

# A curva do livro aberto, que fecha a capa embaixo.
CURVA = """<svg class="curva" viewBox="0 0 1440 90" preserveAspectRatio="none" aria-hidden="true"><path d="M0 0 H1440 V40 Q1080 90 720 40 Q360 90 0 40 Z" fill="#D9541E"/></svg>"""


def ancora(texto):
    t = unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "-", t).strip("-")


def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"\*(.+?)\*", r"<em>\1</em>", t)

    def link(m):
        alvo = m.group(2)
        if alvo in PAGINAS:
            alvo = f"../{PAGINAS[alvo][0]}/"
        return f'<a href="{alvo}">{m.group(1)}</a>'

    t = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", link, t)
    t = re.sub(r"(?<![\w/\"])(gov\.br/anpd|reportaproblem\.apple\.com)", r'<a href="https://\1">\1</a>', t)
    t = re.sub(r"(\[[A-ZÇÃÉÍÓÚÊÂ ,\-]+\])", r"<mark>\1</mark>", t)
    return t


def tabela(linhas):
    linhas = [[c.strip() for c in l.strip("|").split("|")] for l in linhas if not re.match(r"^\|[-| ]+\|$", l)]
    cab, *corpo = linhas
    out = ['<div class="tabela"><table><thead><tr>' + "".join(f"<th>{inline(c)}</th>" for c in cab) + "</tr></thead><tbody>"]
    for l in corpo:
        out.append("<tr>" + "".join(f'<td data-rotulo="{html.escape(cab[i])}">{inline(c)}</td>' for i, c in enumerate(l)) + "</tr>")
    out.append("</tbody></table></div>")
    return "\n".join(out)


def converter(md):
    """Devolve (título, aviso, data, seções), cada seção com título, âncora e HTML."""
    md = re.sub(r"\A---\n.*?\n---\n", "", md, flags=re.S)
    titulo, aviso, data = "", "", ""
    secoes = [{"titulo": None, "ancora": "inicio", "html": []}]
    lista, tab = [], []

    def fechar():
        if lista:
            secoes[-1]["html"].append("<ul>" + "".join(f"<li>{inline(i)}</li>" for i in lista) + "</ul>")
            lista.clear()
        if tab:
            secoes[-1]["html"].append(tabela(tab))
            tab.clear()

    for l in md.split("\n"):
        if l.startswith("|"):
            tab.append(l)
            continue
        if l.startswith("- "):
            lista.append(l[2:])
            continue
        fechar()
        if not l.strip():
            continue
        if l.startswith("# "):
            titulo = l[2:]
        elif l.startswith("## "):
            secoes.append({"titulo": l[3:], "ancora": ancora(l[3:]), "html": []})
        elif l.startswith("### "):
            secoes[-1]["html"].append(f"<h3>{inline(l[4:])}</h3>")
        elif l.startswith("Versão preliminar"):
            m = re.match(r"(Versão preliminar[^.]*\.)\s*(.*)", l)
            aviso, data = m.group(1), m.group(2)
        else:
            secoes[-1]["html"].append(f"<p>{inline(l)}</p>")
    fechar()
    return titulo, aviso, data, secoes


CSS = """
@font-face { font-family: "Young Serif"; src: url("../fontes/YoungSerif-Regular.ttf"); font-display: swap; }
@font-face { font-family: "Hanken Grotesk"; src: url("../fontes/HankenGrotesk.ttf"); font-weight: 100 900; font-display: swap; }
:root {
  color-scheme: light;
  --creme: #FFF1E3; --papel: #FFF8F1; --borda: #E6CFB9; --sutil: #F5E3D0;
  --texto: #1C1410; --corpo: #2E221B; --secundario: #7A6352;
  --marca: #D9541E; --link: #A33C10; --laranja100: #FBE0D2; --laranja800: #7E2E0C;
  --serif: "Young Serif", Georgia, serif; --sans: "Hanken Grotesk", -apple-system, system-ui, sans-serif;
}
* { box-sizing: border-box; }
html { scroll-behavior: smooth; scroll-padding-top: 84px; }
body { margin: 0; background: var(--creme); color: var(--corpo); font: 17px/1.65 var(--sans); -webkit-font-smoothing: antialiased; }
a { color: var(--link); text-underline-offset: 3px; }
mark { background: var(--laranja100); color: var(--laranja800); padding: 1px 5px; border-radius: 5px; font-weight: 600; font-size: .92em; }
strong { color: var(--texto); }

.capa-laranja { background: var(--marca); color: var(--creme); position: relative; overflow: hidden; }
.capa-laranja .barras { position: absolute; right: max(24px, calc(50% - 540px)); top: 70px; width: min(34vw, 340px); opacity: .16; }
.curva { display: block; width: 100%; height: 70px; margin-top: -1px; }
.topo { position: relative; z-index: 2; }
.topo .faixa { max-width: 1080px; margin: 0 auto; padding: 14px 24px; display: flex; align-items: center; justify-content: space-between; gap: 16px; }
.marca { display: inline-flex; align-items: center; gap: 9px; text-decoration: none; }
.marca svg { width: 32px; height: 32px; }
.marca span { font-family: var(--serif); color: var(--marca); font-size: 24px; letter-spacing: -.04em; line-height: 1; }
.capa-laranja .marca span { color: var(--creme); }
.abas { display: flex; gap: 4px; background: rgba(255,241,227,.16); padding: 4px; border-radius: 999px; }
.abas a { text-decoration: none; color: var(--creme); font-weight: 600; font-size: 14px; padding: 6px 14px; border-radius: 999px; white-space: nowrap; }
.abas a[aria-current] { background: var(--creme); color: var(--marca); }

.capa { position: relative; z-index: 1; max-width: 1080px; margin: 0 auto; padding: 64px 24px 24px; }
.sobretitulo { font-size: 13px; font-weight: 700; letter-spacing: .12em; text-transform: uppercase; color: rgba(255,241,227,.78); margin: 0 0 12px; }
h1 { font-family: var(--serif); font-weight: 400; color: var(--creme); font-size: clamp(36px, 6vw, 56px); line-height: 1.05; letter-spacing: -.025em; margin: 0 0 20px; max-width: 14em; }
.meta { display: flex; flex-wrap: wrap; align-items: center; gap: 10px 14px; color: rgba(255,241,227,.85); font-size: 15px; }
.meta mark { background: rgba(255,241,227,.2); color: var(--creme); }
.selo { display: inline-flex; align-items: center; gap: 7px; background: var(--creme); color: var(--marca); font-weight: 600; font-size: 14px; padding: 5px 12px; border-radius: 999px; }
.selo::before { content: ""; width: 7px; height: 7px; border-radius: 50%; background: var(--marca); }

.grade { max-width: 1080px; margin: 0 auto; padding: 24px 24px 56px; display: grid; grid-template-columns: 240px minmax(0, 1fr); gap: 56px; align-items: start; }
.sumario { position: sticky; top: 28px; }
.sumario p { font-size: 12px; font-weight: 700; letter-spacing: .12em; text-transform: uppercase; color: var(--secundario); margin: 0 0 10px; }
.sumario ol { list-style: none; margin: 0; padding: 0; border-left: 2px solid var(--borda); }
.sumario a { display: flex; gap: 10px; padding: 5px 0 5px 14px; margin-left: -2px; border-left: 2px solid transparent; color: var(--secundario); text-decoration: none; font-size: 14.5px; line-height: 1.35; }
.sumario a:hover { color: var(--texto); border-left-color: var(--marca); }
.sumario li { padding: 0; margin: 0; }
.sumario li::before { display: none; }
.sumario a b { font-family: var(--serif); font-weight: 400; color: var(--marca); min-width: 1.4em; }

.texto { max-width: 680px; }
.texto > .intro p:first-child { font-size: 19px; color: var(--texto); }
section { padding-top: 8px; }
section + section { margin-top: 36px; border-top: 1px solid var(--borda); padding-top: 36px; }
h2 { font-family: var(--serif); font-weight: 400; color: var(--texto); font-size: 28px; line-height: 1.2; letter-spacing: -.015em; margin: 0 0 14px; }
.numero { display: block; font-family: var(--serif); color: var(--marca); font-size: 15px; letter-spacing: .04em; margin-bottom: 6px; }
h3 { font-size: 17px; color: var(--texto); margin: 26px 0 6px; }
p { margin: 0 0 14px; }
ul { margin: 0 0 14px; padding: 0; list-style: none; }
li { position: relative; padding-left: 22px; margin-bottom: 8px; }
li::before { content: ""; position: absolute; left: 4px; top: .7em; width: 7px; height: 7px; border-radius: 50%; background: var(--marca); }

section.destaque { background: var(--marca); color: var(--creme); border: 0; border-radius: 26px; padding: 30px 30px 16px; margin-top: 0; box-shadow: 0 18px 40px -22px rgba(126,46,12,.7); }
section.destaque + section { border-top: 0; }
.destaque h2, .destaque strong { color: var(--creme); }
.destaque .numero { color: rgba(255,241,227,.7); }
.destaque li { padding-left: 34px; margin-bottom: 12px; color: var(--creme); font-size: 17.5px; }
.destaque li::before { content: "✓"; left: 0; top: .15em; width: 22px; height: 22px; line-height: 22px; text-align: center; font-size: 12px; font-weight: 800; color: var(--marca); background: var(--creme); }

.tabela { margin: 6px 0 16px; border: 1px solid var(--borda); border-radius: 16px; overflow: hidden; background: var(--papel); }
table { width: 100%; border-collapse: collapse; font-size: 15px; line-height: 1.5; }
th { background: var(--sutil); color: var(--texto); text-align: left; font-size: 13px; font-weight: 700; letter-spacing: .03em; padding: 11px 14px; }
td { padding: 12px 14px; vertical-align: top; border-top: 1px solid var(--borda); }
td:first-child { color: var(--texto); font-weight: 600; }

.rodape { background: var(--marca); }
.rodape .marca span { color: var(--creme); }
.proximo { box-shadow: 0 10px 24px -16px rgba(0,0,0,.5); }
.rodape .faixa { max-width: 1080px; margin: 0 auto; padding: 32px 24px 48px; display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 18px; }
.proximo { text-decoration: none; display: flex; flex-direction: column; background: var(--creme); border: 0; border-radius: 16px; padding: 14px 20px; }
.proximo small { color: var(--secundario); font-size: 13px; }
.proximo span { font-family: var(--serif); color: var(--texto); font-size: 20px; }

@media (max-width: 860px) {
  .grade { grid-template-columns: 1fr; gap: 28px; padding-top: 28px; }
  .sumario { position: static; background: var(--papel); border: 1px solid var(--borda); border-radius: 18px; padding: 18px 20px 12px; }
  .capa { padding-top: 40px; }
  .capa-laranja .barras { top: auto; bottom: 18px; width: 30vw; opacity: .12; }
}
@media (max-width: 560px) {
  body { font-size: 16.5px; }
  .topo .faixa { padding: 10px 16px; }
  .curva { height: 36px; }
  .capa-laranja .barras { display: none; }
  .capa, .grade { padding-left: 18px; padding-right: 18px; }
  .rodape .faixa { padding-left: 18px; padding-right: 18px; }
  section.destaque { padding: 24px 20px 10px; border-radius: 20px; }
  .tabela { border: 0; background: none; border-radius: 0; }
  table, thead, tbody, tr, td { display: block; }
  thead { display: none; }
  tr { background: var(--papel); border: 1px solid var(--borda); border-radius: 14px; padding: 6px 4px; margin-bottom: 10px; }
  td { border: 0; padding: 6px 12px; }
  td::before { content: attr(data-rotulo); display: block; font-size: 11.5px; font-weight: 700; letter-spacing: .06em; text-transform: uppercase; color: var(--secundario); }
}
@media print {
  .topo, .sumario, .rodape { display: none; }
  .grade { display: block; padding-top: 0; }
  body { background: #fff; }
}
"""

MODELO = """<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#FFF1E3">
<title>{nome} · Traça</title>
<style>{css}</style></head>
<body>
<div class="capa-laranja">
{barras}
<header class="topo"><div class="faixa">
<a class="marca" href="../" aria-label="Traça">{icone_principal}<span>traça</span></a>
<nav class="abas" aria-label="Documentos">{abas}</nav>
</div></header>
<div class="capa">
<p class="sobretitulo">{nome}</p>
<h1>{titulo}</h1>
<div class="meta">{selo}<span>{data}</span></div>
</div>
</div>
{curva}
<div class="grade">
<nav class="sumario" aria-label="Nesta página"><p>Nesta página</p><ol>{sumario}</ol></nav>
<article class="texto">
{corpo}
</article>
</div>
<footer class="rodape"><div class="faixa">
<a class="marca" href="../" aria-label="Traça">{icone_principal}<span>traça</span></a>
<a class="proximo" href="../{outra_pasta}/"><small>Leia também</small><span>{outra_nome} →</span></a>
</div></footer>
</body></html>
"""

for arq, (pasta, nome) in PAGINAS.items():
    titulo, aviso, data, secoes = converter((atlas / arq).read_text())
    corpo, sumario = [], []
    n = 0
    for s in secoes:
        if s["titulo"] is None:
            corpo.append('<div class="intro">' + "\n".join(s["html"]) + "</div>")
            continue
        n += 1
        classe = ' class="destaque"' if s["titulo"] == "O resumo" else ""
        rotulo = re.sub(r"^\d+\.\s*", "", s["titulo"])
        corpo.append(f'<section id="{s["ancora"]}"{classe}><h2><span class="numero">{n:02d}</span>{inline(rotulo)}</h2>\n'
                     + "\n".join(s["html"]) + "</section>")
        sumario.append(f'<li><a href="#{s["ancora"]}"><b>{n:02d}</b>{html.escape(rotulo)}</a></li>')
    outra_pasta, outra_nome = next(v for k, v in PAGINAS.items() if k != arq)
    abas = "".join(
        f'<a href="../{p}/"{" aria-current=\"page\"" if p == pasta else ""}>{"Privacidade" if p == "privacidade" else "Termos"}</a>'
        for p, _ in PAGINAS.values())
    pagina = MODELO.format(
        titulo=html.escape(titulo), nome=html.escape(nome), css=CSS, icone_principal=ICONE_PRINCIPAL,
        barras=BARRAS, curva=CURVA, abas=abas,
        selo=f'<span class="selo">{html.escape(aviso.rstrip("."))}</span>' if aviso else "",
        data=inline(data), sumario="".join(sumario), corpo="\n".join(corpo),
        outra_pasta=outra_pasta, outra_nome=outra_nome)
    destino = saida / pasta
    destino.mkdir(parents=True, exist_ok=True)
    (destino / "index.html").write_text(pagina)
    print(destino / "index.html")
