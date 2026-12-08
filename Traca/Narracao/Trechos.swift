import Foundation

/// O pedaço do livro que vai para a voz (objeto Narração, atributo Trecho).
/// Começa onde a voz vai tocar e termina perto dos 5 minutos, no fim de um parágrafo
/// ou na virada de capítulo, o que vier antes.
nonisolated struct Trecho: Codable, Hashable, Identifiable {
    /// Onde a voz começa: o parágrafo e a letra dentro dele.
    let inicio: Posicao
    /// Último parágrafo do trecho, incluído.
    let ultimoParagrafo: Int
    let palavras: Int

    var id: Posicao { inicio }
    var primeiroParagrafo: Int { inicio.paragrafo }
    var paragrafos: ClosedRange<Int> { inicio.paragrafo...ultimoParagrafo }

    /// Se uma posição do livro está dentro deste trecho.
    func contem(_ p: Posicao) -> Bool {
        p >= inicio && p.paragrafo <= ultimoParagrafo
    }
}

nonisolated enum CortadorDeTrechos {
    /// Duração-alvo de cada trecho: cerca de 5 minutos (Atlas, objeto Narração).
    static let duracaoAlvo: TimeInterval = 5 * 60

    /// Ritmo usado para estimar a duração antes de gerar. Medido com a Canora no capítulo 1 de
    /// *Vidas Secas*: perto de 129 palavras por minuto com a Beatriz e 141 com o Rafael.
    static let palavrasPorMinuto: Double = 135

    static var palavrasPorTrecho: Int { Int(duracaoAlvo / 60 * palavrasPorMinuto) }

    /// O primeiro minuto do livro, gerado na importação nas duas vozes (objeto Narração, ciclo de vida).
    static var palavrasDoPrimeiroMinuto: Int { Int(palavrasPorMinuto) }

    /// Quando o play cai num ponto sem narração, o primeiro trecho é curto (cerca de 20 segundos),
    /// para a voz começar logo. Os seguintes vão dobrando até os 5 minutos: o servidor gera
    /// perto de 3 vezes mais rápido que o tempo do áudio, então cada trecho fica pronto
    /// enquanto o anterior toca e a voz não para na virada.
    static let palavrasDoPrimeiroTrecho = 45

    static func palavrasDoProximo(depoisDe trecho: Trecho) -> Int {
        min(palavrasPorTrecho, max(palavrasDoPrimeiroTrecho, trecho.palavras * 2))
    }

    /// O trecho que começa numa posição: vai juntando parágrafos até passar dos 5 minutos
    /// e para antes do começo de um capítulo novo. Nunca corta no meio de um parágrafo.
    static func trecho(aPartirDe inicio: Posicao, em texto: TextoDoLivro, palavras alvo: Int = palavrasPorTrecho) -> Trecho? {
        let total = texto.paragrafos.count
        guard inicio.paragrafo >= 0, inicio.paragrafo < total else { return nil }
        let comecosDeCapitulo = Set(texto.capitulos.map(\.primeiroParagrafo))
        var soma = 0
        var i = inicio.paragrafo
        while true {
            let t = texto.paragrafos[i].texto
            if i == inicio.paragrafo {
                let ns = t as NSString
                soma += TextoDoLivro.contarPalavras(ns.substring(from: min(max(0, inicio.deslocamento), ns.length)))
            } else {
                soma += TextoDoLivro.contarPalavras(t)
            }
            let proximo = i + 1
            if proximo >= total || soma >= alvo || comecosDeCapitulo.contains(proximo) { break }
            i = proximo
        }
        return Trecho(inicio: inicio, ultimoParagrafo: i, palavras: soma)
    }

    /// O trecho que vem logo depois de outro, começando no parágrafo seguinte.
    static func proximo(depoisDe trecho: Trecho, em texto: TextoDoLivro) -> Trecho? {
        self.trecho(aPartirDe: Posicao(paragrafo: trecho.ultimoParagrafo + 1, deslocamento: 0), em: texto,
                    palavras: palavrasDoProximo(depoisDe: trecho))
    }
}
