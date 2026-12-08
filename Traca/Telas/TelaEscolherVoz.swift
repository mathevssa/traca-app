import AVFoundation
import SwiftUI

/// Escolher a voz (CMC-004): o livro recém-importado, a lista de vozes com amostra
/// e a primeira já marcada. Ao confirmar, o player abre e a narração começa sozinha.
struct TelaEscolherVoz: View {
    let livroID: UUID
    @Environment(EstadoDoApp.self) private var app
    @State private var vozes: [OpcaoDeVoz] = []
    @State private var escolhida: String?
    @State private var amostra = Amostra()

    private var livro: LivroGuardado? { app.biblioteca.livros.first { $0.id == livroID } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let livro {
                    HStack(spacing: 14) {
                        CapaDoLivro(titulo: livro.titulo, imagem: app.biblioteca.capa(de: livro), raio: 8, tamanhoDoTitulo: 12)
                            .frame(width: 60, height: 86)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark").font(.system(size: 12, weight: .bold))
                                Text("LIVRO IMPORTADO").tracking(0.96)
                            }
                            .font(Fonte.ui(12, .semibold, relativoA: .caption))
                            .foregroundStyle(Cor.sucesso)
                            Text(livro.titulo)
                                .font(Fonte.marca(22, relativoA: .title2))
                                .tracking(-0.44)
                                .foregroundStyle(Cor.texto)
                            if let autor = livro.autor {
                                Text(autor).font(Fonte.ui(14, relativoA: .subheadline)).foregroundStyle(Cor.textoSecundario)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Escolha a voz")
                        .font(Fonte.marca(30, relativoA: .title))
                        .tracking(-0.6)
                        .foregroundStyle(Cor.texto)
                    Text("Ouça uma amostra de cada uma. Dá para trocar depois.")
                        .font(Fonte.ui(16))
                        .foregroundStyle(Paleta.neutro700)
                }
                VStack(spacing: 10) {
                    ForEach(vozes) { voz in linha(voz) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Vozes em português do Brasil")
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 160)
        }
        .background(Cor.fundo)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottom) { confirmar }
        .onAppear {
            vozes = Vozes.servico.vozes
            // A primeira voz da lista vem pré-selecionada (fluxo Começar a usar o Traça).
            escolhida = escolhida ?? vozes.first?.id
        }
        .onDisappear { amostra.parar() }
    }

    private func linha(_ voz: OpcaoDeVoz) -> some View {
        let marcada = escolhida == voz.id
        let tocando = amostra.tocando == voz.id
        return HStack(spacing: 14) {
            Button {
                tocando ? amostra.parar() : amostra.tocar(voz.id, de: app.biblioteca.narracoes(de: livroID),
                                                         texto: livro.flatMap(app.biblioteca.texto(de:)))
            } label: {
                Image(systemName: tocando ? "pause.fill" : "play.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Cor.marca)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular, in: Circle())
            }
            .accessibilityLabel(tocando ? "Pausar a amostra de \(voz.nome)" : "Ouvir a amostra de \(voz.nome)")

            Button { escolhida = voz.id } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(voz.nome)
                            .font(Fonte.ui(17, .semibold, relativoA: .headline))
                            .foregroundStyle(Cor.texto)
                        if tocando {
                            HStack(spacing: 6) {
                                Image(systemName: "waveform").font(.system(size: 12, weight: .semibold))
                                Text("Tocando a amostra")
                            }
                            .font(Fonte.ui(13, .semibold, relativoA: .caption))
                            .foregroundStyle(Cor.link)
                        }
                    }
                    Spacer()
                    Circle()
                        .strokeBorder(marcada ? Cor.marca : Paleta.neutro500, lineWidth: 2)
                        .frame(width: 24, height: 24)
                        .overlay { if marcada { Circle().fill(Cor.marca).frame(width: 12, height: 12) } }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(marcada ? .isSelected : [])
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(marcada ? Cor.fundoElevado : .clear, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(marcada ? Cor.marca : Cor.borda, lineWidth: marcada ? 2 : 1))
    }

    private var confirmar: some View {
        VStack(spacing: 8) {
            let nome = vozes.first { $0.id == escolhida }?.nome ?? ""
            BotaoPrincipal(titulo: "Começar a ouvir com \(nome)", icone: "play.fill") {
                amostra.parar()
                EstadoDoApp.idDaVozEscolhida = escolhida
                if let livro { app.abrir(livro) }
            }
            Text("5 minutos grátis, sem cadastro.")
                .font(Fonte.ui(13, relativoA: .caption))
                .foregroundStyle(Paleta.neutro700)
                .padding(.bottom, 4)
        }
        .padding(12)
        .vidroDePainel()
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
    }
}

/// Toca a amostra curta de uma voz.
///
/// Se o começo do livro já foi gerado nessa voz (o primeiro minuto, na importação), a amostra
/// lê o próprio livro e para no fim de uma frase. Senão, toca a amostra que vem dentro do app:
/// a primeira frase de *Vidas Secas*.
@Observable
final class Amostra {
    private(set) var tocando: String?
    private var player: AVPlayer?
    private var observadorDoFim: Any?
    private var observadorDoArquivo: NSObjectProtocol?

    /// Duração mínima da amostra tirada do livro, antes de parar no fim de uma frase.
    private static let duracaoMinima: TimeInterval = 8

    func tocar(_ voz: String, de narracoes: NarracoesGuardadas? = nil, texto: TextoDoLivro? = nil) {
        parar()
        var arquivo = Bundle.main.url(forResource: "amostra-\(voz)", withExtension: "m4a")
        var fim: TimeInterval?
        if let narracoes, let texto,
           let doLivro = narracoes.todas().first(where: { $0.voz == voz && $0.trecho.inicio == .inicio }) {
            arquivo = doLivro.arquivo
            fim = Self.fimDeFrase(em: doLivro, texto: texto)
        }
        guard let arquivo else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        let item = AVPlayerItem(url: arquivo)
        let p = AVPlayer(playerItem: item)
        if let fim {
            let momento = NSValue(time: CMTime(seconds: fim, preferredTimescale: 600))
            observadorDoFim = p.addBoundaryTimeObserver(forTimes: [momento], queue: .main) { [weak self] in
                MainActor.assumeIsolated { self?.parar() }
            }
        }
        observadorDoArquivo = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.parar() }
        }
        player = p
        tocando = voz
        p.play()
    }

    func parar() {
        player?.pause()
        if let o = observadorDoFim { player?.removeTimeObserver(o) }
        if let o = observadorDoArquivo { NotificationCenter.default.removeObserver(o) }
        observadorDoFim = nil
        observadorDoArquivo = nil
        player = nil
        tocando = nil
    }

    /// O momento em que a voz começa a primeira palavra depois de uma frase terminada,
    /// passados alguns segundos de amostra.
    private static func fimDeFrase(em audio: AudioGerado, texto: TextoDoLivro) -> TimeInterval? {
        let marcas = audio.marcas
        for (i, m) in marcas.enumerated() where i + 1 < marcas.count && marcas[i + 1].inicio >= duracaoMinima {
            guard m.paragrafo < texto.paragrafos.count else { continue }
            let ns = texto.paragrafos[m.paragrafo].texto as NSString
            let fimDaPalavra = m.local + m.tamanho
            guard fimDaPalavra <= ns.length else { continue }
            let depois = ns.substring(from: fimDaPalavra).prefix(3)
            let palavra = ns.substring(with: NSRange(location: m.local, length: m.tamanho))
            if (palavra + depois).contains(where: { ".!?…".contains($0) }) { return marcas[i + 1].inicio }
        }
        return nil
    }
}
