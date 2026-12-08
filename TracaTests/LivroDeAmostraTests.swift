import Testing
import Foundation
@testable import Traca

/// O livro de amostra, Vidas Secas, que vem dentro do app (fluxo Começar a usar o Traça, CMC-009).
@MainActor
struct LivroDeAmostraTests {
    @Test func amostraVemNoAppEAbre() throws {
        let url = try #require(Bundle.main.url(forResource: "vidas-secas", withExtension: "epub"))
        let lido = try LeitorDeLivros.ler(url)
        #expect(lido.titulo == "Vidas Secas")
        #expect(lido.autor == "Graciliano Ramos")
        #expect(lido.texto.capitulos.map(\.titulo) == ["Mudança", "Fabiano", "Cadeia", "Sinha Vitória", "O menino mais novo",
            "O menino mais velho", "Inverno", "Festa", "Baleia", "Contas", "O soldado amarelo", "O mundo coberto de penas", "Fuga"])
        #expect(lido.texto.numeroDePalavras > 24_000)
        // Grafia atual: a abertura do livro e nenhuma forma de 1938.
        #expect(lido.texto.paragrafos.prefix(3).contains { $0.texto.hasPrefix("Na planície avermelhada os juazeiros alargavam duas manchas verdes.") })
        let antigas = ["seccas", "Victoria", "amarello", "elle", "aquelle", "idéa", "cahiu", "pêlo"]
        for p in lido.texto.paragrafos {
            for a in antigas { #expect(!p.texto.split(whereSeparator: { !$0.isLetter }).contains(Substring(a)), "\(a) em: \(p.texto.prefix(60))") }
        }
    }

    @Test func amostraFicaForaDaBibliotecaDoLeitor() async throws {
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("amostra-\(UUID().uuidString)")
        let doLeitor = Biblioteca(pasta: pasta.appendingPathComponent("Biblioteca"))
        let amostra = Biblioteca(pasta: pasta.appendingPathComponent("Amostra"))
        let url = try #require(Bundle.main.url(forResource: "vidas-secas", withExtension: "epub"))
        _ = try #require(await amostra.importar([url]))
        #expect(amostra.livros.count == 1)
        #expect(doLeitor.livros.isEmpty && !doLeitor.jaImportou)
    }
}
