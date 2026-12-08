import Foundation

/// As narrações prontas de um livro, guardadas no aparelho, dentro da pasta do livro.
/// O áudio e a marcação de tempo ficam guardados e tocam sem internet, e excluir o livro
/// apaga tudo junto (objeto Narração, ciclo de vida).
///
/// O tocador e a importação (o primeiro minuto do livro) usam a mesma pasta. Uma geração
/// em andamento fica registrada aqui, para os dois não pedirem o mesmo trecho duas vezes.
final class NarracoesGuardadas {
    let pasta: URL

    init(pasta: URL) {
        self.pasta = pasta
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
    }

    /// Como cada narração fica anotada no índice. O arquivo é guardado pelo nome, porque o
    /// caminho da pasta do app muda quando o app é atualizado.
    private nonisolated struct Registro: Codable {
        let trecho: Trecho
        let voz: String
        let arquivo: String
        let duracao: TimeInterval
        let marcas: [MarcaDeTempo]
        let geradaEm: Date
    }

    private var indice: URL { pasta.appendingPathComponent("indice.json") }

    private func registros() -> [Registro] {
        guard let dados = try? Data(contentsOf: indice) else { return [] }
        return (try? JSONDecoder().decode([Registro].self, from: dados)) ?? []
    }

    /// Todas as narrações prontas deste livro, nas duas vozes.
    func todas() -> [AudioGerado] {
        registros().compactMap { r in
            let url = pasta.appendingPathComponent(r.arquivo)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return AudioGerado(trecho: r.trecho, voz: r.voz, arquivo: url, duracao: r.duracao, marcas: r.marcas)
        }
    }

    /// Onde gravar o áudio de uma narração nova.
    func novoArquivo(extensao: String) -> URL {
        pasta.appendingPathComponent("\(UUID().uuidString).\(extensao)")
    }

    /// Anota uma narração que ficou pronta. O arquivo já precisa estar dentro da pasta.
    func guardar(_ audio: AudioGerado) {
        var lista = registros().filter { !($0.voz == audio.voz && $0.trecho.inicio == audio.trecho.inicio) }
        lista.append(Registro(trecho: audio.trecho, voz: audio.voz, arquivo: audio.arquivo.lastPathComponent,
                              duracao: audio.duracao, marcas: audio.marcas, geradaEm: .now))
        try? JSONEncoder().encode(lista).write(to: indice, options: .atomic)
    }

    // MARK: Gerações em andamento

    private static var emAndamento: [String: Task<AudioGerado, Error>] = [:]

    private func chave(_ inicio: Posicao, _ voz: String) -> String {
        "\(pasta.path)|\(inicio.paragrafo).\(inicio.deslocamento)|\(voz)"
    }

    func emAndamento(_ inicio: Posicao, voz: String) -> Task<AudioGerado, Error>? {
        Self.emAndamento[chave(inicio, voz)]
    }

    func registrar(_ tarefa: Task<AudioGerado, Error>?, _ inicio: Posicao, voz: String) {
        Self.emAndamento[chave(inicio, voz)] = tarefa
    }
}
