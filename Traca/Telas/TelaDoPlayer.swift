import StoreKit
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Player (OUV-001 a OUV-017): o texto com a frase e a palavra faladas destacadas,
/// rolando sozinho, a barra de controles em vidro e os painéis de velocidade,
/// capítulos e marcações, vozes e timer.
struct TelaDoPlayer: View {
    let tocador: Tocador
    @Environment(\.dismiss) private var fechar
    @Environment(EstadoDoApp.self) private var app
    @State private var seguindoAVoz = true
    @State private var painel: PainelDoPlayer?
    @State private var aviso: AvisoDoPlayer?
    @State private var tarefaDoAviso: Task<Void, Never>?
    @State private var atualizandoPagamento = false
    /// A barra de controles recolhida numa aba na lateral.
    @State private var controlesRecolhidos = false
    /// Rolagem linha a linha: a posição da rolagem, a altura visível e o último ponto pedido.
    @State private var posicaoDaRolagem = ScrollPosition()
    @State private var alturaVisivel: CGFloat = 0
    @State private var ultimoAlvo: CGFloat = -1
    /// A faixa de baixo que o iPhone reserva (a da barrinha de início).
    @State private var margemSeguraDeBaixo: CGFloat = 0
    /// Onde está a linha da palavra falada (nil quando ela não está desenhada).
    @State private var ultimaLinha: CGFloat?
    /// A barra se recolhe sozinha depois de 15 segundos sem toque na tela.
    @State private var ultimoToque = Date()
    @State private var observadorDeToques: ToqueNaTela?

    private var livro: LivroGuardado? { app.livroDoTocador }

    var body: some View {
        ScrollViewReader { rolagem in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    ForEach(Array(tocador.texto.paragrafos.enumerated()), id: \.offset) { i, p in
                        // Tocar numa frase leva a voz para o começo dela (fluxo Ouvir um livro).
                        ParagrafoView(paragrafo: p, estado: estado(de: i)) { local in
                            seguindoAVoz = true
                            tocador.tocar(aPartirDoParagrafo: i, local: local)
                        }
                        .id(i)
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 6)
                .padding(.bottom, 300)
                .coordinateSpace(.named(ParagrafoView.espacoDoTexto))
            }
            .scrollIndicators(.hidden)
            .scrollPosition($posicaoDaRolagem)
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.containerSize.height }) { _, h in alturaVisivel = h }
            .onPreferenceChange(LinhaDaVoz.self) { y in
                Task { @MainActor in
                    ultimaLinha = y
                    seguirLinha(y)
                }
            }
            .onScrollPhaseChange { _, nova in
                // O leitor rolou com o dedo: a rolagem automática para (fluxo Ouvir um livro).
                if nova == .interacting { seguindoAVoz = false }
            }
            .onChange(of: tocador.paragrafoAtual) { _, p in
                guard seguindoAVoz else { return }
                withAnimation(.easeInOut(duration: 0.4)) { rolagem.scrollTo(p, anchor: UnitPoint(x: 0, y: 0.3)) }
            }
            .onAppear {
                // Depois do primeiro desenho da tela, para a rolagem não voltar ao topo.
                Task { @MainActor in rolagem.scrollTo(tocador.paragrafoAtual, anchor: UnitPoint(x: 0, y: 0.3)) }
                if tocador.estado == .parado { tocador.comecarDaPosicaoSalva() }
            }
            .overlay(alignment: .bottom) {
                ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 12) {
                    if !seguindoAVoz {
                        // OUV-003: a pílula para voltar a acompanhar a voz.
                        Button { acompanharLeitura(rolagem) } label: {
                            Text("Acompanhar leitura")
                                .font(Fonte.ui(15, .semibold))
                                .foregroundStyle(Cor.texto)
                                .padding(.horizontal, 18)
                                .frame(minHeight: 44)
                                .contentShape(Capsule())
                        }
                        .glassEffect(.regular, in: Capsule())
                    }
                    if let aviso = app.avisoNoPlayer {
                        // IMP-004: o livro já estava na biblioteca, e é ele que abre.
                        AvisoFlutuante(texto: aviso.texto, icone: "books.vertical") { app.avisoNoPlayer = nil }
                            .padding(.horizontal, 6)
                    }
                    if let aviso {
                        AvisoFlutuante(texto: aviso.texto, icone: aviso.icone) { self.aviso = nil }
                            .padding(.horizontal, 6)
                    }
                    if app.avisoDoTeto {
                        // Aviso do teto do teste (objeto Assinatura, decisão de 14/11/2026).
                        AvisoFlutuante(texto: "Você usou as 3 horas de voz do teste grátis. O que já foi preparado continua tocando, e o resto do livro volta quando a assinatura começar.", icone: "hourglass") {
                            app.avisoDoTeto = false
                        }
                        .padding(.horizontal, 6)
                    }
                    if app.avisoDeCarencia { avisoDeCarencia }
                    if app.tocandoAmostra && tocador.estado != .fim {
                        // Com a barra recolhida, o convite encolhe para a aba caber ao lado, sem cobrir o botão.
                        conviteDaAmostra
                            .padding(.trailing, controlesRecolhidos ? BarraDoPlayer.Aba.largura - 10 + 8 : 0)
                    }
                    if tocador.estado == .erro { avisoDeErro }
                    if !controlesRecolhidos {
                        BarraDoPlayer(tocador: tocador, nomeDaVoz: nomeDaVoz, marcar: marcar, abrir: { painel in
                            withAnimation(.spring(duration: 0.35)) { self.painel = painel }
                        }, recolher: {
                            withAnimation(.spring(duration: 0.35)) { controlesRecolhidos = true }
                        })
                        // Abre da direita para a esquerda e fecha de volta para a direita, rumo à aba.
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                // A coluna ocupa a largura toda, para a pílula e os avisos ficarem no centro.
                .frame(maxWidth: .infinity)
                // Com a barra recolhida, a pílula desce até a margem de baixo; a aba fica na borda direita.
                if controlesRecolhidos {
                    BarraDoPlayer.Aba(tocador: tocador) {
                        withAnimation(.spring(duration: 0.35)) { controlesRecolhidos = false }
                    }
                    .padding(.trailing, -10)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
                }
                // A largura toda da tela, com a aba sempre na borda direita, mesmo sozinha.
                .frame(maxWidth: .infinity, alignment: .bottomTrailing)
                .padding(.horizontal, 10)
                // A mesma margem dos lados vale para baixo, perto da borda da tela.
                .padding(.bottom, 10 - margemSeguraDeBaixo)
                .animation(.snappy, value: aviso)
                .animation(.spring(duration: 0.35), value: seguindoAVoz)
            }
        }
        .background(Cor.fundo)
        .onGeometryChange(for: CGFloat.self, of: { $0.safeAreaInsets.bottom }) { _, m in margemSeguraDeBaixo = m }
        .safeAreaInset(edge: .top) { topo }
        .overlay {
            if tocador.estado == .fim { fimDoLivro }
        }
        .overlay { paineis }
        .onDisappear {
            app.avisoNoPlayer = nil
            observadorDeToques?.view?.removeGestureRecognizer(observadorDeToques!)
        }
        .onAppear { observarToques() }
        .task {
            // Recolhe a barra depois de 15 segundos sem toque na tela (decisão de 08/12/2026).
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if !controlesRecolhidos, painel == nil, Date().timeIntervalSince(ultimoToque) >= 15 {
                    withAnimation(.spring(duration: 0.35)) { controlesRecolhidos = true }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: Topo

    private var topo: some View {
        VStack(spacing: 8) {
            cabecalho
            if app.tocandoAmostra { seloDaAmostra } else if app.acesso == .antesDoTeste { contadorGratis }
        }
        .padding(.bottom, 4)
        .background(Cor.fundo.opacity(0.92))
    }

    /// CMC-005 e CMC-007: quanto falta dos 5 minutos grátis, ou o aviso de que acabaram.
    private var contadorGratis: some View {
        let m = app.minutosGratis
        let fracao = min(m.tocados / MinutosGratis.limite, 1)
        return HStack(spacing: 10) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Cor.textoSecundario.opacity(0.25))
                    Capsule().fill(m.acabaram ? Cor.textoSecundario : Cor.marca).frame(width: g.size.width * fracao)
                }
            }
            .frame(width: 44, height: 4)
            Text(m.acabaram ? "Os 5 minutos grátis acabaram" : "Faltam \(FormatoDeTempo.relogio(m.restantes)) dos 5 minutos grátis")
                .font(Fonte.ui(13, .semibold, relativoA: .caption))
                .monospacedDigit()
                .foregroundStyle(Cor.texto)
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .glassEffect(.regular, in: Capsule())
        .accessibilityElement(children: .combine)
    }

    /// CMC-009: o selo no lugar do contador dos 5 minutos, porque a amostra não gasta o tempo grátis.
    private var seloDaAmostra: some View {
        HStack(spacing: 8) {
            Image(systemName: "books.vertical")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Paleta.neutro700)
            Text("Livro de amostra")
                .font(Fonte.ui(13, .semibold, relativoA: .caption))
                .foregroundStyle(Cor.texto)
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .glassEffect(.regular, in: Capsule())
        .accessibilityElement(children: .combine)
    }

    /// CMC-009: o convite para ouvir um livro do leitor, acima dos controles.
    private var conviteDaAmostra: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Gostou da voz?")
                    .font(Fonte.ui(15, .semibold))
                    .foregroundStyle(Cor.texto)
                Text("Ouça 5 minutos de um livro seu, grátis.")
                    .font(Fonte.ui(13, relativoA: .footnote))
                    .foregroundStyle(Paleta.neutro700)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { app.escolherLivroDaAmostra() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "doc.badge.plus").font(.system(size: 15, weight: .semibold))
                    Text("Escolher livro").font(Fonte.ui(15, .semibold))
                }
                .foregroundStyle(Cor.fundo)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Cor.acao, in: Capsule())
                .shadow(color: Cor.marca.opacity(0.35), radius: 12, y: 8)
            }
            .buttonStyle(.plain)
        }
        .padding(EdgeInsets(top: 10, leading: 18, bottom: 10, trailing: 10))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    /// ASS-003: a cobrança não passou; o leitor ouve o que já foi gerado durante a carência.
    private var avisoDeCarencia: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "creditcard").foregroundStyle(Cor.alerta)
            VStack(alignment: .leading, spacing: 4) {
                Text("Não conseguimos renovar sua assinatura").font(Fonte.ui(15, .semibold)).foregroundStyle(Cor.texto)
                Text("Houve um problema com o pagamento. Para continuar ouvindo o livro, atualize a forma de pagamento.")
                    .font(Fonte.ui(14, relativoA: .subheadline)).foregroundStyle(Paleta.neutro700)
                Button { atualizandoPagamento = true } label: {
                    HStack(spacing: 6) {
                        Text("Atualizar pagamento nos Ajustes")
                        Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .semibold))
                    }
                    .font(Fonte.ui(14, .semibold, relativoA: .subheadline))
                    .foregroundStyle(Cor.link)
                    .frame(minHeight: 36)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color(hex: 0xF8E7C4), in: RoundedRectangle(cornerRadius: 16))
        .manageSubscriptionsSheet(isPresented: $atualizandoPagamento)
    }

    private var cabecalho: some View {
        HStack {
            Button { fechar() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Cor.texto)
                    .frame(width: 44, height: 44)
            }
            .glassEffect(.regular, in: Circle())
            .accessibilityLabel(app.tocandoAmostra ? "Voltar" : "Voltar para a biblioteca")
            Spacer()
            VStack(spacing: 2) {
                Text(tocador.livro.titulo ?? "")
                    .font(Fonte.marca(17, relativoA: .headline))
                    .foregroundStyle(Cor.texto)
                    .lineLimit(1)
                if let cap = NomesDeCapitulo.cabecalho(tocador.texto, capitulo: tocador.capituloAtual) {
                    Text(cap)
                        .font(Fonte.caption)
                        .foregroundStyle(Cor.textoSecundario)
                        .lineLimit(1)
                }
            }
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 12)
    }

    // MARK: Painéis

    @ViewBuilder private var paineis: some View {
        if let painel {
            ZStack(alignment: .bottom) {
                Escurecimento { fecharPainel() }
                Group {
                    switch painel {
                    case .velocidade:
                        PainelDeVelocidade(tocador: tocador, fechar: fecharPainel)
                    case .capitulos(let aba):
                        PainelDeCapitulos(tocador: tocador, livro: livro, abaInicial: aba, fechar: fecharPainel) { p, local in
                            fecharPainel()
                            seguindoAVoz = true
                            tocador.tocar(aPartirDoParagrafo: p, local: local)
                        } excluirMarcacao: { m in
                            if let id = livro?.id { app.bibliotecaDoTocador.excluirMarcacao(id, m.id) }
                        }
                    case .vozes:
                        PainelDeVozes(tocador: tocador, fechar: fecharPainel) { id in
                            EstadoDoApp.idDaVozEscolhida = id
                            fecharPainel()
                            // OUV-006: a voz nova só entra no próximo capítulo.
                            if tocador.trocarVoz(id) { mostrar(.vozNoProximoCapitulo) }
                        }
                    case .timer:
                        PainelDeTimer(tocador: tocador, fechar: fecharPainel)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10 - margemSeguraDeBaixo)
                .padding(.top, painel.ocupaATela ? 150 : 0)
                .gesture(DragGesture().onEnded { if $0.translation.height > 60 { fecharPainel() } })
                .transition(.move(edge: .bottom))
            }
        }
    }

    /// Rola o texto para a linha da palavra falada ficar a 30% do alto da tela, a cada linha nova.
    private func seguirLinha(_ y: CGFloat?) {
        guard seguindoAVoz, let y, alturaVisivel > 0 else { return }
        let alvo = max(0, y - alturaVisivel * 0.3)
        guard abs(alvo - ultimoAlvo) > 8 else { return }
        ultimoAlvo = alvo
        withAnimation(.easeInOut(duration: 0.5)) { posicaoDaRolagem.scrollTo(y: alvo) }
    }

    /// "Acompanhar leitura": volta a seguir a voz e leva o texto até a linha falada.
    private func acompanharLeitura(_ rolagem: ScrollViewProxy) {
        seguindoAVoz = true
        ultimoAlvo = -1
        if let y = ultimaLinha {
            seguirLinha(y)
        } else {
            withAnimation { rolagem.scrollTo(tocador.paragrafoAtual, anchor: UnitPoint(x: 0, y: 0.3)) }
        }
    }

    /// Qualquer toque na tela conta como atividade, sem atrapalhar o toque em si.
    private func observarToques() {
        guard observadorDeToques == nil,
              let janela = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first
        else { ultimoToque = Date(); return }
        let r = ToqueNaTela { ultimoToque = Date() }
        janela.addGestureRecognizer(r)
        observadorDeToques = r
        ultimoToque = Date()
    }

    private func fecharPainel() {
        withAnimation(.spring(duration: 0.3)) { painel = nil }
    }

    private var nomeDaVoz: String {
        VozDoIPhone().vozes.first { $0.id == tocador.idDaVozEscolhida }?.nome ?? ""
    }

    // MARK: Marcar e avisos

    /// Marcar salva o ponto atual na hora, sem pedir confirmação, e mostra "Marcação salva".
    private func marcar() {
        guard let id = livro?.id else { return }
        app.bibliotecaDoTocador.marcar(id, tocador.posicaoAtual, capitulo: tocador.capituloAtual)
        mostrar(.marcacaoSalva)
    }

    private func mostrar(_ novo: AvisoDoPlayer) {
        aviso = novo
        tarefaDoAviso?.cancel()
        tarefaDoAviso = Task {
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { aviso = nil }
        }
    }

    /// OUV-016: o livro acabou. Na biblioteca ele passa a mostrar "Terminado".
    private var fimDoLivro: some View {
        ZStack(alignment: .bottom) {
            Escurecimento {}
            VStack(spacing: 18) {
                CapaDoLivro(titulo: tocador.livro.titulo ?? "", imagem: tocador.livro.capa.flatMap(UIImage.init(data:)), raio: 8, tamanhoDoTitulo: 10)
                    .frame(width: 72, height: 104)
                Text("Você terminou \(tocador.livro.titulo ?? "")")
                    .font(Fonte.marca(28, relativoA: .title))
                    .tracking(-0.56)
                    .foregroundStyle(Cor.texto)
                    .multilineTextAlignment(.center)
                VStack(spacing: 10) {
                    BotaoPrincipal(titulo: "Voltar para a biblioteca") { fechar() }
                    Button {
                        if let id = app.livroDoTocador?.id { app.bibliotecaDoTocador.recomecar(id) }
                        tocador.tocar(aPartirDoParagrafo: 0)
                    } label: {
                        Text("Ouvir de novo")
                            .font(Fonte.headline)
                            .foregroundStyle(Cor.texto)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(.white.opacity(0.55), in: Capsule())
                            .overlay(Capsule().strokeBorder(Cor.texto.opacity(0.08)))
                    }
                }
                .padding(.top, 4)
            }
            .padding(EdgeInsets(top: 26, leading: 20, bottom: 20, trailing: 20))
            .vidroDePainel()
            .padding(8)
            .accessibilityAddTraits(.isModal)
        }
    }

    /// Texto e botão de OUV-011 (fluxo Ouvir um livro, Estados de UI).
    private var avisoDeErro: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Não deu para preparar a voz deste trecho agora.")
                .font(Fonte.body)
                .foregroundStyle(Cor.texto)
            Button("Tentar de novo") { tocador.tentarDeNovo() }
                .font(Fonte.headline)
                .foregroundStyle(Cor.link)
                .frame(minHeight: 44)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
    }

    private func estado(de i: Int) -> ParagrafoView.Estado {
        if i < tocador.paragrafoAtual { return .lido }
        if i > tocador.paragrafoAtual { return .aLer }
        return .atual(tocador.palavraAtual?.paragrafo == i ? tocador.palavraAtual : nil)
    }
}

/// Os painéis que sobem da base no player.
enum PainelDoPlayer: Equatable {
    case velocidade
    case capitulos(PainelDeCapitulos.Aba)
    case vozes
    case timer

    /// Capítulos e marcações ocupam quase a tela toda (OUV-007).
    var ocupaATela: Bool { if case .capitulos = self { true } else { false } }
}

/// Avisos curtos que aparecem por cima da barra e somem sozinhos.
enum AvisoDoPlayer: Equatable {
    case marcacaoSalva
    case vozNoProximoCapitulo

    var texto: String {
        switch self {
        case .marcacaoSalva: "Marcação salva"
        case .vozNoProximoCapitulo: "A nova voz começa no próximo capítulo."
        }
    }

    var icone: String {
        switch self {
        case .marcacaoSalva: "bookmark.fill"
        case .vozNoProximoCapitulo: "waveform"
        }
    }
}

/// Um parágrafo do livro. Só o parágrafo da voz muda a cada palavra; os outros ficam parados,
/// o que mantém a rolagem leve mesmo em livros com milhares de parágrafos.
struct ParagrafoView: View, Equatable {
    enum Estado: Equatable { case lido, aLer, atual(MarcaDeTempo?) }

    let paragrafo: Paragrafo
    let estado: Estado
    /// Recebe a posição (dentro do parágrafo) do começo da frase tocada.
    var aoTocarFrase: (Int) -> Void = { _ in }

    static func == (a: ParagrafoView, b: ParagrafoView) -> Bool {
        a.paragrafo == b.paragrafo && a.estado == b.estado
    }

    var body: some View {
        if paragrafo.tipo == .titulo {
            Text(paragrafo.texto)
                .font(Fonte.marca(24, relativoA: .title2))
                .tracking(-0.48)
                .foregroundStyle(Cor.textoSecundario)
                .padding(.top, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { aoTocarFrase(0) }
        } else {
            textoPorFrases
                .font(Fonte.leitura)
                .lineSpacing(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                // O iOS informa onde cada pedaço do texto foi desenhado; com isso, o toque
                // vira a frase que estava debaixo do dedo.
                .overlayPreferenceValue(Text.LayoutKey.self) { desenhos in
                    GeometryReader { geo in
                        Color.clear
                            .contentShape(Rectangle())
                            .onTapGesture { ponto in
                                aoTocarFrase(frase(em: ponto, desenhos: desenhos, geo: geo) ?? 0)
                            }
                            .preference(key: LinhaDaVoz.self, value: linhaDaPalavra(desenhos: desenhos, geo: geo))
                    }
                }
        }
    }

    /// O parágrafo montado frase por frase, cada uma marcada com onde ela começa.
    private var textoPorFrases: Text {
        let estilizado = textoComDestaque
        let texto = paragrafo.texto
        let total = (texto as NSString).length
        var inicios = paragrafo.frases.map(\.location).filter { $0 < total }
        if inicios.first != 0 { inicios.insert(0, at: 0) }
        // A palavra falada vira um pedaço próprio, marcado, para a tela saber em que linha ela está.
        var cortes = Set(inicios)
        var palavra: NSRange?
        if case .atual(let m?) = estado, m.local < total {
            let r = NSRange(location: m.local, length: max(1, min(m.tamanho, total - m.local)))
            palavra = r
            cortes.insert(r.location)
            if NSMaxRange(r) < total { cortes.insert(NSMaxRange(r)) }
        }
        let ordenados = cortes.sorted()
        var resultado = Text("")
        for (k, inicio) in ordenados.enumerated() {
            let fim = k + 1 < ordenados.count ? ordenados[k + 1] : total
            guard fim > inicio, let rs = Range(NSRange(location: inicio, length: fim - inicio), in: texto),
                  let ra = Range(rs, in: estilizado) else { continue }
            let daFrase = inicios.last { $0 <= inicio } ?? 0
            var pedaco = Text(AttributedString(estilizado[ra])).customAttribute(InicioDaFrase(local: daFrase))
            if palavra?.location == inicio { pedaco = pedaco.customAttribute(PalavraFalada()) }
            resultado = Text("\(resultado)\(pedaco)")
        }
        return resultado
    }

    static let espacoDoTexto = "texto"

    /// Onde fica, no texto inteiro, o alto da linha da palavra falada.
    private func linhaDaPalavra(desenhos: Text.LayoutKey.Value, geo: GeometryProxy) -> CGFloat? {
        guard case .atual(_?) = estado else { return nil }
        let topo = geo.frame(in: .named(Self.espacoDoTexto)).minY
        for d in desenhos {
            let origem = geo[d.origin]
            for linha in d.layout {
                for pedaco in linha where pedaco[PalavraFalada.self] != nil {
                    return topo + origem.y + pedaco.typographicBounds.rect.minY
                }
            }
        }
        return nil
    }

    /// Acha a frase desenhada no ponto tocado. Toque no espaço entre linhas vai para a frase mais perto.
    private func frase(em ponto: CGPoint, desenhos: Text.LayoutKey.Value, geo: GeometryProxy) -> Int? {
        var melhor: (distancia: CGFloat, local: Int)?
        for d in desenhos {
            let origem = geo[d.origin]
            for linha in d.layout {
                for pedaco in linha {
                    guard let marca = pedaco[InicioDaFrase.self] else { continue }
                    let r = pedaco.typographicBounds.rect.offsetBy(dx: origem.x, dy: origem.y)
                    let dx = max(r.minX - ponto.x, 0, ponto.x - r.maxX)
                    let dy = max(r.minY - ponto.y, 0, ponto.y - r.maxY)
                    let distancia = dy * 4 + dx // a linha certa importa mais que a coluna
                    if distancia == 0 { return marca.local }
                    if melhor == nil || distancia < melhor!.distancia { melhor = (distancia, marca.local) }
                }
            }
        }
        return melhor?.local
    }

    /// No parágrafo atual: o que já foi lido fica mais claro, a frase falada ganha fundo
    /// laranja-claro e a palavra falada fica em laranja e negrito (OUV-001).
    private var textoComDestaque: AttributedString {
        var a = AttributedString(paragrafo.texto)
        switch estado {
        case .lido:
            a.foregroundColor = Cor.leituraFeita
        case .aLer, .atual(nil):
            a.foregroundColor = Cor.texto
        case .atual(let marca?):
            a.foregroundColor = Cor.texto
            let s = paragrafo.texto as NSString
            let frase = paragrafo.frases.first { NSLocationInRange(marca.local, $0) }
                ?? NSRange(location: marca.local, length: marca.tamanho)
            if let antes = Range(NSRange(location: 0, length: frase.location), in: paragrafo.texto),
               let r = Range(antes, in: a) {
                a[r].foregroundColor = Cor.leituraFeita
            }
            if let rf = Range(frase, in: paragrafo.texto), let r = Range(rf, in: a) {
                a[r].backgroundColor = Cor.leituraFrase
            }
            let palavra = NSRange(location: marca.local, length: min(marca.tamanho, s.length - marca.local))
            if let rp = Range(palavra, in: paragrafo.texto), let r = Range(rp, in: a) {
                a[r].foregroundColor = Cor.leituraPalavra
                a[r].font = Fonte.ui(22, .bold)
            }
        }
        return a
    }
}

/// Marca invisível em cada frase do texto: onde ela começa dentro do parágrafo.
struct InicioDaFrase: TextAttribute {
    let local: Int
}

/// Marca invisível na palavra que a voz está falando.
struct PalavraFalada: TextAttribute {}

/// O alto da linha da palavra falada, no texto inteiro, para a rolagem seguir a voz.
struct LinhaDaVoz: PreferenceKey {
    static let defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = value ?? nextValue() }
}

/// Percebe o começo de cada toque na janela e desiste na hora, sem segurar nem cancelar o toque.
final class ToqueNaTela: UIGestureRecognizer {
    private let aoTocar: () -> Void

    init(aoTocar: @escaping () -> Void) {
        self.aoTocar = aoTocar
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        aoTocar()
        state = .failed
    }
}
