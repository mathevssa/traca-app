import Foundation

/// A voz de IA do Traça: o modelo Canora Portuguese, rodando no servidor de voz do próprio Traça
/// (pasta Servidor). Vozes Beatriz e Rafael (objeto Narração, atributo Voz).
///
/// O app manda o texto do trecho e recebe de volta o áudio em m4a e o momento em que cada
/// palavra começa, com a posição da palavra no texto enviado.
final class VozDaCanora: ServicoDeVoz {
    /// A Beatriz aparece primeiro, já marcada, e o Rafael em seguida (fluxo Começar a usar o Traça).
    let vozes = [OpcaoDeVoz(id: "beatriz", nome: "Beatriz"), OpcaoDeVoz(id: "rafael", nome: "Rafael")]
    let extensao = "m4a"

    private let endereco: URL
    private let chave: String
    private let sessao: URLSession

    /// A Canora, se o app foi compilado com o endereço e a chave do servidor (Config/Secrets.xcconfig).
    static var configurada: VozDaCanora? {
        let info = Bundle.main.infoDictionary ?? [:]
        guard let servidor = (info["TracaServidorDeVoz"] as? String)?.trimmingCharacters(in: .whitespaces),
              let chave = (info["TracaChaveDeVoz"] as? String)?.trimmingCharacters(in: .whitespaces),
              !servidor.isEmpty, !chave.isEmpty, !servidor.contains("$("),
              let endereco = URL(string: "https://\(servidor)/narrar") else { return nil }
        return VozDaCanora(endereco: endereco, chave: chave)
    }

    init(endereco: URL, chave: String) {
        self.endereco = endereco
        self.chave = chave
        let config = URLSessionConfiguration.default
        // Um trecho de 5 minutos leva perto de 2 minutos no servidor, que só responde no fim.
        config.timeoutIntervalForRequest = 300
        config.timeoutIntervalForResource = 300
        config.waitsForConnectivity = false
        sessao = URLSession(configuration: config)
    }

    enum Erro: Error { case servidor(Int), resposta }

    private nonisolated struct Pedido: Encodable {
        let texto: String
        let voz: String
    }

    private nonisolated struct Resposta: Decodable {
        nonisolated struct Marca: Decodable {
            let local: Int
            let tamanho: Int
            let inicio: TimeInterval
        }
        let audio: String
        let duracao: TimeInterval
        let marcas: [Marca]
    }

    func gerar(_ trecho: Trecho, de texto: TextoDoLivro, voz: String, destino: URL) async throws -> AudioGerado {
        let (fala, inicios) = Self.montarTexto(trecho, de: texto)
        var pedido = URLRequest(url: endereco)
        pedido.httpMethod = "POST"
        pedido.setValue("application/json", forHTTPHeaderField: "Content-Type")
        pedido.setValue("Bearer \(chave)", forHTTPHeaderField: "Authorization")
        pedido.httpBody = try JSONEncoder().encode(Pedido(texto: fala, voz: voz))

        let (dados, resposta) = try await sessao.data(for: pedido)
        let codigo = (resposta as? HTTPURLResponse)?.statusCode ?? 0
        guard codigo == 200 else { throw Erro.servidor(codigo) }
        let r = try JSONDecoder().decode(Resposta.self, from: dados)
        guard let audio = Data(base64Encoded: r.audio), !audio.isEmpty else { throw Erro.resposta }
        try? FileManager.default.removeItem(at: destino)
        try audio.write(to: destino)

        // A posição de cada palavra vem no texto enviado; volta para (parágrafo, posição no parágrafo).
        let marcas = r.marcas.map { m -> MarcaDeTempo in
            let (p, local) = Self.localizar(m.local, em: inicios)
            return MarcaDeTempo(paragrafo: p, local: local, tamanho: m.tamanho, inicio: m.inicio)
        }
        return AudioGerado(trecho: trecho, voz: voz, arquivo: destino, duracao: r.duracao,
                           marcas: marcas.sorted { $0.inicio < $1.inicio })
    }
}
