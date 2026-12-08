import SwiftUI

/// Ajuda: como colocar um livro no Traça, os formatos aceitos e como salvar um arquivo no iPhone.
/// Abre pelo botão de ajuda no topo da Biblioteca (pedido do Matheus em 08/12/2026).
/// Texto aprovado pelo Matheus em 08/12/2026 (fluxo Importar e excluir livros, Ajuda).
/// Nas Boas-vindas (CMC-013), `escolherLivro` vem preenchido: os passos 1 e 3 mudam, porque ainda não há
/// o + nem a Biblioteca, e o botão "Escolher um livro do iPhone" fica fixo no fim (decisão de 08/12/2026).
struct TelaAjuda: View {
    var escolherLivro: (() -> Void)? = nil
    @Environment(\.dismiss) private var fechar

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                topo
                secaoImportar
                secaoFormatos
                secaoSalvar
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            if let escolherLivro {
                BotaoPrincipal(titulo: "Escolher um livro do iPhone", icone: "doc.badge.plus") {
                    escolherLivro()
                    fechar()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .background(Cor.fundo.opacity(0.92))
            }
        }
        .background(Cor.fundo)
        .overlay(alignment: .topTrailing) {
            Button { fechar() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Cor.texto)
                    .frame(width: 44, height: 44)
            }
            .glassEffect(.regular, in: Circle())
            .padding(.trailing, 16)
            .padding(.top, 16)
            .accessibilityLabel("Fechar")
        }
    }

    // MARK: Topo

    private var topo: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Cor.textoSobreAcao)
                .frame(width: 60, height: 60)
                .background(Cor.marca, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.top, 48)
            Text("Como trazer seus livros")
                .font(Fonte.marca(32, relativoA: .largeTitle))
                .tracking(-0.64)
                .foregroundStyle(Cor.texto)
            Text("O Traça lê em voz alta os ebooks que você já tem. Veja como colocar um livro aqui.")
                .font(Fonte.body)
                .foregroundStyle(Paleta.neutro700)
        }
    }

    // MARK: Importar

    private var secaoImportar: some View {
        VStack(alignment: .leading, spacing: 12) {
            Sobretitulo(texto: "Importar um livro")
            destaqueCompartilhar
            VStack(spacing: 0) {
                if escolherLivro == nil {
                    Passo(numero: 1, icone: "plus", titulo: "Toque no +",
                          texto: "Ele fica no topo da Biblioteca.")
                } else {
                    Passo(numero: 1, icone: "doc.badge.plus", titulo: "Toque em Escolher um livro do iPhone",
                          texto: "O botão fica no fim desta tela.")
                }
                Passo(numero: 2, icone: "folder", titulo: "Escolha o arquivo",
                      texto: "O app Arquivos abre. Você pode escolher vários livros de uma vez.")
                Passo(numero: 3, icone: "waveform", titulo: "Pronto para ouvir",
                      texto: escolherLivro == nil
                          ? "O livro aparece na Biblioteca. Toque nele para começar."
                          : "Você escolhe a voz e o livro começa a tocar.", ultimo: true)
            }
            .cartao()
        }
    }

    /// O jeito mais simples ganha destaque: compartilhar de outro app direto para o Traça.
    private var destaqueCompartilhar: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Cor.textoSobreAcao)
                .frame(width: 44, height: 44)
                .background(Cor.marca, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text("O jeito mais prático")
                    .font(Fonte.ui(17, .semibold))
                    .foregroundStyle(Cor.texto)
                Text("De outro app: abra o arquivo, toque em Compartilhar e escolha o Traça.")
                    .font(Fonte.callout)
                    .foregroundStyle(Paleta.neutro800)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(Paleta.laranja100, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Paleta.laranja200))
        .accessibilityElement(children: .combine)
    }

    // MARK: Formatos

    private var secaoFormatos: some View {
        VStack(alignment: .leading, spacing: 12) {
            Sobretitulo(texto: "Formatos aceitos")
            VStack(alignment: .leading, spacing: 16) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 86), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(["EPUB", "PDF", "MOBI", "AZW3", "FB2", "TXT", "RTF"], id: \.self) { f in
                        HStack(spacing: 6) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Cor.marca)
                            Text(f)
                                .font(Fonte.ui(14, .semibold))
                                .foregroundStyle(Cor.texto)
                        }
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(Paleta.laranja100, in: Capsule())
                    }
                }
                Divider().overlay(Cor.borda)
                Restricao(icone: "lock.fill", titulo: "Livros com proteção não abrem",
                          texto: "Livros comprados em lojas como Kindle e Apple Books costumam ter proteção contra cópia (DRM). Use arquivos sem proteção.")
                // PDF escaneado (objeto Livro, decisão de 08/12/2026).
                Restricao(icone: "doc.viewfinder", titulo: "PDFs escaneados não funcionam",
                          texto: "Se o PDF é uma foto das páginas, não há texto para a voz ler. Prefira EPUB ou um PDF com texto.")
                // Limite de segurança (objeto Livro). Pedido do Matheus em 08/12/2026 para aparecer na Ajuda.
                Restricao(icone: "scalemass", titulo: "Até 200 MB por arquivo",
                          texto: "E até 2 milhões de palavras por livro, bem mais que qualquer livro comum.")
            }
            .padding(18)
            .cartao()
        }
    }

    /// Um aviso do que não abre, com ícone num círculo.
    private struct Restricao: View {
        let icone: String
        let titulo: String
        let texto: String

        var body: some View {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icone)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Paleta.laranja800)
                    .frame(width: 32, height: 32)
                    .background(Paleta.laranja100, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(titulo)
                        .font(Fonte.ui(16, .semibold))
                        .foregroundStyle(Cor.texto)
                    Text(texto)
                        .font(Fonte.callout)
                        .foregroundStyle(Paleta.neutro700)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Salvar no iPhone

    private var secaoSalvar: some View {
        VStack(alignment: .leading, spacing: 12) {
            Sobretitulo(texto: "Salvar um livro no iPhone")
            Text("O livro precisa estar no app Arquivos. Veja como levar ele até lá:")
                .font(Fonte.callout)
                .foregroundStyle(Paleta.neutro700)
            VStack(spacing: 10) {
                Origem(icone: "safari", titulo: "Baixado da internet",
                       texto: "No Safari, toque no link do livro e em Baixar. Ele vai para a pasta Downloads, no app Arquivos.")
                Origem(icone: "envelope", titulo: "Recebido por e-mail ou mensagem",
                       texto: "Toque no anexo, depois em Compartilhar e em Salvar em Arquivos.")
                Origem(icone: "laptopcomputer", titulo: "Guardado no computador",
                       texto: "Coloque o arquivo no iCloud Drive pelo computador. Ele aparece no app Arquivos do iPhone.")
            }
        }
    }
}

// MARK: - Peças da tela

/// Um passo numerado, com a linha ligando ao próximo.
private struct Passo: View {
    let numero: Int
    let icone: String
    let titulo: String
    let texto: String
    var ultimo = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Image(systemName: icone)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Cor.textoSobreAcao)
                    .frame(width: 40, height: 40)
                    .background(Cor.marca, in: Circle())
                if !ultimo {
                    Capsule().fill(Paleta.laranja200)
                        .frame(width: 3)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 4)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("\(numero). \(titulo)")
                    .font(Fonte.ui(17, .semibold))
                    .foregroundStyle(Cor.texto)
                Text(texto)
                    .font(Fonte.callout)
                    .foregroundStyle(Paleta.neutro700)
            }
            .padding(.top, 8)
            .padding(.bottom, ultimo ? 0 : 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 18)
        .padding(.top, numero == 1 ? 18 : 0)
        .padding(.bottom, ultimo ? 18 : 0)
        .accessibilityElement(children: .combine)
    }
}

/// De onde o livro pode vir, com o caminho até o app Arquivos.
private struct Origem: View {
    let icone: String
    let titulo: String
    let texto: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icone)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(Cor.marca)
                .frame(width: 44, height: 44)
                .background(Paleta.laranja100, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(titulo)
                    .font(Fonte.ui(16, .semibold))
                    .foregroundStyle(Cor.texto)
                Text(texto)
                    .font(Fonte.callout)
                    .foregroundStyle(Paleta.neutro700)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .cartao()
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    /// O cartão da Ajuda: fundo claro, borda fina e cantos arredondados.
    func cartao() -> some View {
        background(Cor.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Cor.fundoSutil))
    }
}
