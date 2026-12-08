import Testing
import Foundation
@testable import Traca

/// O livro de amostra, O Alienista, que vem dentro do app (fluxo Começar a usar o Traça, CMC-009).
@MainActor
struct LivroDeAmostraTests {
    @Test func amostraVemNoAppEAbre() throws {
        let url = try #require(Bundle.main.url(forResource: "o-alienista", withExtension: "epub"))
        let lido = try LeitorDeLivros.ler(url)
        #expect(lido.titulo == "O Alienista")
        #expect(lido.autor == "Machado de Assis")
        #expect(lido.texto.capitulos.count == 13)
        #expect(lido.texto.capitulos.first?.titulo == "I. De como Itaguahy ganhou uma casa de orates")
        #expect(lido.texto.capitulos.last?.titulo == "XIII. Plus Ultra!")
        #expect(lido.texto.numeroDePalavras > 16_000)
        // O erro de digitalização "ltaguahy" foi corrigido.
        #expect(!lido.texto.paragrafos.contains { $0.texto.contains("ltaguahy") })
    }

    @Test func amostraFicaForaDaBibliotecaDoLeitor() async throws {
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("amostra-\(UUID().uuidString)")
        let doLeitor = Biblioteca(pasta: pasta.appendingPathComponent("Biblioteca"))
        let amostra = Biblioteca(pasta: pasta.appendingPathComponent("Amostra"))
        let url = try #require(Bundle.main.url(forResource: "o-alienista", withExtension: "epub"))
        _ = try #require(await amostra.importar([url]))
        #expect(amostra.livros.count == 1)
        #expect(doLeitor.livros.isEmpty && !doLeitor.jaImportou)
    }
}
