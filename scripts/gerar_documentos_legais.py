"""Gera as páginas públicas dos documentos legais a partir do Atlas.

Uso: python3 scripts/gerar_documentos_legais.py ../atlas-traca-app/legal docs
"""
import re, sys, html, pathlib
atlas, saida = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
fontes = "../fontes"
pags = {"politica-de-privacidade.md": ("privacidade", "Política de Privacidade"),
        "termos-de-uso.md": ("termos", "Termos de Uso")}

def inline(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"\*(.+?)\*", r"<em>\1</em>", t)
    def link(m):
        alvo = m.group(2)
        if alvo in pags: alvo = f"../{pags[alvo][0]}/"
        return f'<a href="{alvo}">{m.group(1)}</a>'
    t = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", link, t)
    t = re.sub(r"(?<![\w/\"])(gov\.br/anpd|reportaproblem\.apple\.com)", r'<a href="https://\1">\1</a>', t)
    t = re.sub(r"(\[[A-ZÇÃÉÍÓÚÊÂ ,\-]+\])", r'<mark>\1</mark>', t)
    return t

def converter(md):
    md = re.sub(r"\A---\n.*?\n---\n", "", md, flags=re.S)
    out, lista, tabela = [], False, []
    def fechar():
        nonlocal lista, tabela
        if lista: out.append("</ul>"); lista = False
        if tabela:
            cab, *linhas = [[c.strip() for c in l.strip("|").split("|")] for l in tabela if not re.match(r"^\|[-| ]+\|$", l)]
            out.append("<table><thead><tr>" + "".join(f"<th>{inline(c)}</th>" for c in cab) + "</tr></thead><tbody>")
            out.extend(["<tr>" + "".join(f"<td>{inline(c)}</td>" for c in l) + "</tr>" for l in linhas])
            out.append("</tbody></table>"); tabela = []
    for l in md.split("\n"):
        if l.startswith("|"): tabela.append(l); continue
        if l.startswith("- "):
            if tabela: fechar()
            if not lista: out.append("<ul>"); lista = True
            out.append(f"<li>{inline(l[2:])}</li>"); continue
        fechar()
        if not l.strip(): continue
        m = re.match(r"(#+) (.*)", l)
        if m: out.append(f"<h{len(m.group(1))}>{inline(m.group(2))}</h{len(m.group(1))}>")
        else: out.append(f"<p>{inline(l)}</p>")
    fechar()
    return "\n".join(out)

modelo = """<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{titulo} · Traça</title>
<style>
@font-face {{ font-family: "Young Serif"; src: url("{fontes}/YoungSerif-Regular.ttf"); }}
@font-face {{ font-family: "Hanken Grotesk"; src: url("{fontes}/HankenGrotesk.ttf"); font-weight: 100 900; }}
:root {{ color-scheme: light; }}
body {{ margin: 0; background: #FFF1E3; color: #1C1410; font: 17px/1.6 "Hanken Grotesk", -apple-system, sans-serif; }}
main {{ max-width: 680px; margin: 0 auto; padding: 48px 22px 80px; }}
.marca {{ display: inline-flex; align-items: center; gap: 9px; text-decoration: none; }}
.marca svg {{ width: 36px; height: 36px; }}
.marca span {{ font-family: "Young Serif", Georgia, serif; color: #D9541E; font-size: 26px; letter-spacing: -0.04em; line-height: 1; }}
h1 {{ font-family: "Young Serif", Georgia, serif; font-weight: 400; font-size: 34px; line-height: 1.15; letter-spacing: -0.02em; margin: 28px 0 8px; }}
h2 {{ font-size: 21px; margin: 40px 0 8px; }}
h3 {{ font-size: 17px; margin: 28px 0 4px; }}
p, li {{ color: #2E221B; }}
ul {{ padding-left: 22px; }}
a {{ color: #A33C10; }}
mark {{ background: #FBE0D2; color: #7E2E0C; padding: 0 3px; border-radius: 4px; }}
table {{ width: 100%; border-collapse: collapse; font-size: 15px; margin: 12px 0; }}
th, td {{ text-align: left; vertical-align: top; padding: 10px 8px; border-bottom: 1px solid #E6CFB9; }}
th {{ color: #4F3D32; }}
main > p:nth-of-type(1) {{ color: #7A6352; font-size: 15px; }}
</style></head>
<body><main>
<a class="marca" href="../" aria-label="Traça">
<svg viewBox="0 0 100 100" aria-hidden="true"><rect width="100" height="100" rx="22.5" fill="#D9541E"/>
<path d="M14 77 Q32 67 50 77 Q68 67 86 77 M28 58 L28 48 M39 60 L39 36 M50 62 L50 23 M61 60 L61 34 M72 58 L72 46" fill="none" stroke="#FFF1E3" stroke-width="8.5" stroke-linecap="round"/></svg>
<span>traça</span></a>
{corpo}
</main></body></html>
"""
for arq, (pasta, titulo) in pags.items():
    corpo = converter((atlas / arq).read_text())
    d = saida / pasta; d.mkdir(parents=True, exist_ok=True)
    (d / "index.html").write_text(modelo.format(titulo=titulo, fontes=fontes, corpo=corpo))
    print(d / "index.html")
