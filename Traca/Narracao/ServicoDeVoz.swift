import Foundation

/// O momento do áudio em que uma palavra começa a ser dita.
/// É o que faz o texto acompanhar a voz (objetos/narracao.md, atributo Marcação de tempo).
nonisolated struct MarcaDeTempo: Codable, Hashable {
    let paragrafo: Int
    /// Onde está a palavra dentro do parágrafo, em unidades UTF-16.
    let local: Int
    let tamanho: Int
    /// Segundos desde o começo do áudio do trecho.
    let inicio: TimeInterval
}

/// O resultado de gerar a voz de um trecho: o arquivo de áudio e o tempo de cada palavra.
nonisolated struct AudioGerado: Codable, Hashable {
    let trecho: Trecho
    let voz: String
    let arquivo: URL
    let duracao: TimeInterval
    let marcas: [MarcaDeTempo]
}

/// Uma voz disponível para o leitor escolher.
nonisolated struct OpcaoDeVoz: Hashable, Identifiable {
    let id: String
    let nome: String
}

/// A peça trocável da voz: a Canora, no servidor de voz do Traça, ou a voz provisória do iPhone
/// quando o app é compilado sem o endereço do servidor.
/// O resto do app só conversa com este contrato, então a troca não mexe em mais nada.
protocol ServicoDeVoz {
    var vozes: [OpcaoDeVoz] { get }
    /// O tipo do arquivo de áudio que a voz grava ("m4a", "caf").
    var extensao: String { get }

    /// Gera o áudio de um trecho e grava em `destino`.
    func gerar(_ trecho: Trecho, de texto: TextoDoLivro, voz: String, destino: URL) async throws -> AudioGerado
}

/// A voz que o app usa: a Canora quando o servidor de voz está configurado
/// (Config/Secrets.xcconfig), senão a voz provisória do iPhone.
enum Vozes {
    static let servico: ServicoDeVoz = VozDaCanora.configurada ?? VozDoIPhone()

    static func nome(de id: String) -> String {
        servico.vozes.first { $0.id == id }?.nome ?? ""
    }
}

extension ServicoDeVoz {
    /// O texto que vai para a voz: os parágrafos do trecho, separados por linha em branco
    /// (o primeiro a partir de onde a voz começa), e onde cada um começa nesse texto,
    /// para traduzir a posição das palavras de volta.
    static func montarTexto(_ trecho: Trecho, de texto: TextoDoLivro) -> (texto: String, inicios: [(paragrafo: Int, inicio: Int, base: Int)]) {
        var s = ""
        var inicios: [(Int, Int, Int)] = []
        for i in trecho.paragrafos {
            if !s.isEmpty { s += "\n\n" }
            let ns = texto.paragrafos[i].texto as NSString
            let base = i == trecho.inicio.paragrafo ? min(max(0, trecho.inicio.deslocamento), ns.length) : 0
            inicios.append((i, (s as NSString).length, base))
            s += ns.substring(from: base)
        }
        return (s, inicios)
    }

    /// Traduz uma posição no texto enviado à voz para (parágrafo, posição no parágrafo).
    static func localizar(_ posicao: Int, em inicios: [(paragrafo: Int, inicio: Int, base: Int)]) -> (paragrafo: Int, local: Int) {
        var atual = inicios[0]
        for i in inicios where i.inicio <= posicao { atual = i }
        return (atual.paragrafo, posicao - atual.inicio + atual.base)
    }
}
