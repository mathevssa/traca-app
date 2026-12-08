import Testing
import Foundation
import UIKit
@testable import Traca

/// Limite de segurança e PDF feito de imagens (objeto Livro, decisão de 08/12/2026).
@MainActor
struct LimiteDoLivroTests {
    let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("limite-\(UUID().uuidString)")

    init() throws {
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
    }

    /// Um TXT com `palavras` palavras, em parágrafos de 100.
    private func txt(_ nome: String, palavras: Int) throws -> URL {
        let paragrafo = Array(repeating: "palavra", count: 100).joined(separator: " ")
        let texto = Array(repeating: paragrafo, count: palavras / 100).joined(separator: "\n\n")
        let url = pasta.appendingPathComponent(nome)
        try texto.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test func livroComPalavrasDemaisNaoAbre() throws {
        let url = try txt("enorme.txt", palavras: 2_050_000)
        #expect(throws: ErroDeLeitura.grandeDemais) { try LeitorDeLivros.ler(url) }
    }

    @Test func livroPertoDoLimiteAbre() async throws {
        let url = try txt("grande.txt", palavras: 1_950_000)
        let inicio = Date()
        let b = Biblioteca(pasta: pasta.appendingPathComponent("biblioteca"))
        let livro = try #require(await b.importar([url]))
        print("Importar 1,95 milhão de palavras levou \(Date().timeIntervalSince(inicio)) s")
        #expect(livro.totalDePalavras == 1_950_000)
        // O texto guardado volta inteiro.
        let texto = try #require(b.texto(de: livro))
        #expect(texto.numeroDePalavras == 1_950_000)
    }

    @Test func arquivoAcimaDe200MBNaoAbre() async throws {
        let url = pasta.appendingPathComponent("gigante.epub")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let h = try FileHandle(forWritingTo: url)
        try h.truncate(atOffset: UInt64(LimiteDoLivro.bytes) + 1)
        try h.close()
        #expect(throws: ErroDeLeitura.grandeDemais) { try LeitorDeLivros.ler(url) }
        let b = Biblioteca(pasta: pasta.appendingPathComponent("biblioteca"))
        #expect(await b.importar([url]) == nil)
        #expect(b.aviso == .erro(.grandeDemais))
    }

    @Test func pdfFeitoDeImagensTemMensagemPropria() throws {
        let url = pasta.appendingPathComponent("escaneado.pdf")
        let pdf = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        try pdf.writePDF(to: url) { ctx in
            for _ in 0..<3 {
                ctx.beginPage()
                UIColor.gray.setFill()
                UIRectFill(CGRect(x: 60, y: 60, width: 475, height: 700))
            }
        }
        #expect(throws: ErroDeLeitura.pdfSemTexto) { try LeitorDeLivros.ler(url) }
        #expect(AvisoDaBiblioteca.erro(.pdfSemTexto).texto
                == "Este PDF é feito de fotos das páginas, sem texto para a voz ler. Tente outra versão do livro, como EPUB.")
    }
}
