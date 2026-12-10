import SwiftUI
import BitChordCore
import PlaybackQueue

// MARK: - Pestañas de la shell

enum JoiTab: Int, CaseIterable, Identifiable {
    case library, explore, search, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .library: return "Biblioteca"
        case .explore: return "Explorar"
        case .search: return "Buscar"
        case .settings: return "Ajustes"
        }
    }

    var icon: String {
        switch self {
        case .library: return "square.stack.fill"
        case .explore: return "sparkles"
        case .search: return "magnifyingglass"
        case .settings: return "slider.horizontal.3"
        }
    }
}

/// La barra flotante de Joi: una cápsula de vidrio con las cuatro pestañas; la activa se rellena.
struct JoiFloatingTabBar: View {
    @Binding var selection: JoiTab

    var body: some View {
        HStack(spacing: 6) {
            ForEach(JoiTab.allCases) { tab in
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        selection = tab
                    }
                } label: {
                    Image(systemName: tab.icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(selection == tab ? Color.black : Color.white.opacity(0.92))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background {
                            if selection == tab {
                                Capsule().fill(Color.white)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
            }
        }
        .padding(6)
        .joiGlass(cornerRadius: 30)
    }
}

// MARK: - Shell con 4 pestañas

struct JoiRootShellView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    @Environment(AppModel.self) private var appModel
    @State private var palette: JoiPalette = .default
    @State private var showFullPlayer = false
    @State private var selectedTab: JoiTab = .library
    /// El feed de inicio (invitado o con cuenta) vive aquí para que Biblioteca lo pinte.
    @State private var homeFeed = HomeFeedModel()
    /// Las categorías de Explorar.
    @State private var explore = ExploreModel()
    /// La búsqueda; el catálogo se cablea al aparecer la pestaña (ver JoiSearchTabView).
    @State private var search = SearchModel()

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                JoiLibraryTabView(adapter: adapter, palette: palette, homeFeed: homeFeed)
                    .tag(JoiTab.library)
                    .toolbar(.hidden, for: .tabBar)

                JoiExploreTabView(adapter: adapter, palette: palette, explore: explore)
                    .tag(JoiTab.explore)
                    .toolbar(.hidden, for: .tabBar)

                JoiSearchTabView(adapter: adapter, palette: palette, search: search)
                    .tag(JoiTab.search)
                    .toolbar(.hidden, for: .tabBar)

                JoiSettingsTabView(adapter: adapter, palette: palette)
                    .tag(JoiTab.settings)
                    .toolbar(.hidden, for: .tabBar)
            }
            .tint(.white)

            // Difuminado inferior: el contenido se desvanece detras de la barra flotante,
            // igual que en Joi, en vez de verse cortado por debajo.
            LinearGradient(
                colors: [
                    palette.bottomRight.opacity(0),
                    palette.bottomRight.opacity(0.72),
                    palette.bottomRight.opacity(0.96),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 132)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)

            VStack(spacing: 10) {
                if let track = adapter.currentItem, !showFullPlayer {
                    JoiMiniBar(
                        track: track,
                        isPlaying: adapter.isPlaying,
                        onTogglePlay: { adapter.togglePlayPause() },
                        onNext: { adapter.nextTrack() }
                    )
                    .onTapGesture { showFullPlayer = true }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                JoiFloatingTabBar(selection: $selectedTab)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .fullScreenCover(isPresented: $showFullPlayer) {
            JoiNowPlayingView(adapter: adapter, palette: palette, isPresented: $showFullPlayer)
        }
        .task(id: adapter.currentItem?.artworkURL) {
            palette = await JoiArtworkOptimizer.shared.palette(for: adapter.currentItem?.artworkURL)
        }
        .onAppear(perform: applyPreviewArguments)
        .preferredColorScheme(.dark)
    }

    /// Solo para las capturas de vista previa: `-joiTab N` abre una pestaña y `-joiPlayer`
    /// abre el reproductor si ya hay una canción. Sin argumentos no hace nada.
    private func applyPreviewArguments() {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-joiTab"), index + 1 < args.count,
           let raw = Int(args[index + 1]), let tab = JoiTab(rawValue: raw) {
            selectedTab = tab
        }
        if args.contains("-joiPlayer") {
            showFullPlayer = true
        }
    }
}

// MARK: - Fila horizontal de estante (Biblioteca y detalle de mood)

/// Una sección del feed: título y fila horizontal de tarjetas (arte 140, título, subtítulo).
private struct JoiShelfRow: View {
    let shelf: JoiGuestShelf
    let onOpen: (JoiMediaItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(shelf.title)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(shelf.items) { item in
                        Button { onOpen(item) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                JoiArtworkView(url: item.artworkURL, cornerRadius: 16, size: 140)
                                Text(item.title)
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(item.artist)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.65))
                                    .lineLimit(1)
                            }
                            .frame(width: 140, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

// MARK: - Biblioteca: listas + feed de inicio (invitado o con cuenta)

private struct JoiLibraryTabView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    let homeFeed: HomeFeedModel
    @Environment(AppModel.self) private var appModel
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player
    private let cols = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    /// El stack de Biblioteca va atado al path del router para `.library`: sin este binding,
    /// `router.open` empuja a un path que ninguna vista lee y la página no aparece.
    private var pathBinding: Binding<[AppRoute]> {
        Binding(get: { router.path(for: .library) }, set: { router.setPath($0, for: .library) })
    }

    var body: some View {
        NavigationStack(path: pathBinding) {
            ZStack {
                JoiAmbientMeshLayer(palette: palette, reduceMotion: adapter.reduceAnimations)

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        if !adapter.isSignedIn {
                            guestBanner
                        }
                        if adapter.isSignedIn, !adapter.playlists.isEmpty {
                            playlistsSection
                        }
                        feedSections
                    }
                    .padding(16)
                    .padding(.bottom, 120)
                }
                .refreshable {
                    await homeFeed.refresh(appModel.repository, listener: appModel.accounts.listenerKey, signedIn: appModel.accounts.isSignedIn)
                }
            }
            .navigationTitle("Biblioteca")
            .toolbarBackground(palette.bottomRight, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationDestination(for: AppRoute.self) { route in
                RouteDestination(route: route)
            }
        }
        .task(id: appModel.accounts.listenerKey) {
            // Otro listener (inicio, cambio de perfil, cierre) tiene su propio feed.
            if !homeFeed.isLoaded(for: appModel.accounts.listenerKey) {
                await homeFeed.load(appModel.repository, listener: appModel.accounts.listenerKey, signedIn: appModel.accounts.isSignedIn)
            }
        }
    }

    private var guestBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Explora sin cuenta")
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
            Text("Inicio, novedades y búsqueda funcionan sin sesión. Inicia sesión para ver tus listas y tu historial.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
            Button {
                adapter.onSignIn?()
            } label: {
                Text("Iniciar sesión con Google")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .joiGlass(cornerRadius: 20)
    }

    private var playlistsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Tus listas")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

            LazyVGrid(columns: cols, spacing: 18) {
                ForEach(adapter.playlists) { item in
                    Button {
                        adapter.onSelectPlaylist?(item)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            JoiArtworkView(url: item.artworkURL, cornerRadius: 18, size: 165)
                            Text(item.title)
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(item.subtitle)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.65))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var feedSections: some View {
        switch homeFeed.state {
        case .loading:
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity)
                .padding(.top, 32)
        case .error(let message):
            VStack(spacing: 10) {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                Button("Reintentar") {
                    Task {
                        await homeFeed.load(appModel.repository, listener: appModel.accounts.listenerKey, signedIn: appModel.accounts.isSignedIn)
                    }
                }
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .joiGlass(cornerRadius: 14)
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 24)
        case .success(let shelves):
            ForEach(shelves.map(JoiGuestShelf.init(shelf:))) { shelf in
                JoiShelfRow(shelf: shelf) { item in
                    openFeedItem(item, from: shelf.title, in: .library)
                }
            }
        }
    }

    /// El tap de una tarjeta del feed, con la misma regla que `BrowseNavigator.openCard`:
    /// canción → suena; colección → se abre su página en esta pestaña.
    private func openFeedItem(_ item: JoiMediaItem, from shelfTitle: String, in tab: AppTab) {
        if let browseId = item.browseId {
            let page = BrowseItem(
                browseId: browseId,
                title: item.title,
                subtitle: item.artist,
                thumbnailUrl: item.artworkURL?.absoluteString,
                type: BrowseType.of(browseId: browseId)
            )
            router.open(AppRoute.item(page), in: tab)
        } else {
            let song = Song(
                videoId: item.id,
                title: item.title,
                artist: item.artist,
                thumbnailUrl: item.artworkURL?.absoluteString
            )
            player.playSong(song, source: QueueSource(title: shelfTitle, type: .home))
        }
    }
}

// MARK: - Explorar: estados de ánimo y géneros

/// Ruta propia de Joi para el detalle de un estado de ánimo: lleva el ítem tal cual,
/// y la vista reconstruye el `MoodGenre` para cargarlo con `MoodGenreModel`.
private struct JoiMoodRoute: Hashable {
    let item: JoiMoodItem
}

private struct JoiExploreTabView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    let explore: ExploreModel
    @Environment(AppModel.self) private var appModel
    @Environment(AppRouter.self) private var router

    private var pathBinding: Binding<[AppRoute]> {
        Binding(get: { router.path(for: .explore) }, set: { router.setPath($0, for: .explore) })
    }

    var body: some View {
        NavigationStack(path: pathBinding) {
            ZStack {
                JoiAmbientMeshLayer(palette: palette, reduceMotion: adapter.reduceAnimations)

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        statusCard
                        moodSections
                    }
                    .padding(16)
                    .padding(.bottom, 120)
                }
                .refreshable {
                    await explore.refresh(appModel.repository)
                }
            }
            .navigationTitle("Explorar")
            .toolbarBackground(palette.bottomRight, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationDestination(for: AppRoute.self) { route in
                RouteDestination(route: route)
            }
            .navigationDestination(for: JoiMoodRoute.self) { route in
                JoiMoodDetailView(item: route.item, palette: palette, reduceMotion: adapter.reduceAnimations)
            }
        }
        .task {
            if !explore.hasLoaded {
                await explore.load(appModel.repository)
            }
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Flujo y transiciones BitChord")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                HStack {
                    Text("AutoMix (BPM / DJ)")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                    Spacer()
                    Text(adapter.autoMixEnabled ? "Activo" : "Desactivado")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.vertical, 10)

                Divider().background(.white.opacity(0.15))

                HStack {
                    Text("Letras sincronizadas")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                    Spacer()
                    Text(adapter.syncedLyricsEnabled ? "Activas" : "Desactivadas")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .padding(.vertical, 10)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .joiGlass(cornerRadius: 20)
        }
    }

    @ViewBuilder
    private var moodSections: some View {
        switch explore.state {
        case .loading:
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity)
                .padding(.top, 32)
        case .error(let message):
            VStack(spacing: 10) {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                Button("Reintentar") {
                    Task { await explore.load(appModel.repository) }
                }
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .joiGlass(cornerRadius: 14)
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 24)
        case .success(let sections):
            ForEach(sections.map(JoiExploreSection.init(section:))) { section in
                VStack(alignment: .leading, spacing: 12) {
                    Text(section.title)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                        .accessibilityAddTraits(.isHeader)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                        ForEach(section.items) { mood in
                            moodCard(mood)
                        }
                    }
                }
            }
        }
    }

    private func moodCard(_ mood: JoiMoodItem) -> some View {
        NavigationLink(value: JoiMoodRoute(item: mood)) {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(mood.stripeColor.map(Color.joiStripe) ?? Color.white.opacity(0.08))
                if let url = mood.thumbnailUrl {
                    JoiArtworkView(url: url, cornerRadius: 0, size: 200)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .opacity(0.85)
                }
                LinearGradient(
                    colors: [.clear, .black.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                Text(mood.title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .padding(12)
            }
            .frame(height: 110)
        }
        .buttonStyle(.plain)
    }
}

/// Las listas de un estado de ánimo o género, en filas horizontales como Biblioteca.
private struct JoiMoodDetailView: View {
    let item: JoiMoodItem
    let palette: JoiPalette
    let reduceMotion: Bool
    @Environment(AppModel.self) private var appModel
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player
    @State private var model = MoodGenreModel()

    private var mood: MoodGenre {
        MoodGenre(
            title: item.title,
            browseId: item.browseId,
            params: item.params,
            thumbnailUrl: item.thumbnailUrl?.absoluteString,
            stripeColor: item.stripeColor
        )
    }

    var body: some View {
        ZStack {
            JoiAmbientMeshLayer(palette: palette, reduceMotion: reduceMotion)

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    switch model.state {
                    case .loading:
                        ProgressView()
                            .tint(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 32)
                    case .error(let message):
                        VStack(spacing: 10) {
                            Text(message)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.75))
                                .multilineTextAlignment(.center)
                            Button("Reintentar") {
                                Task { await model.load(mood, catalog: appModel.repository) }
                            }
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .joiGlass(cornerRadius: 14)
                            .buttonStyle(.plain)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                    case .success(let shelves):
                        ForEach(shelves.map(JoiGuestShelf.init(shelf:))) { shelf in
                            JoiShelfRow(shelf: shelf) { feedItem in
                                openFeedItem(feedItem, from: shelf.title, in: .explore)
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 120)
            }
            .refreshable {
                await model.load(mood, catalog: appModel.repository)
            }
        }
        .navigationTitle(item.title)
        .task {
            if !model.hasLoaded {
                await model.load(mood, catalog: appModel.repository)
            }
        }
    }

    private func openFeedItem(_ item: JoiMediaItem, from shelfTitle: String, in tab: AppTab) {
        if let browseId = item.browseId {
            let page = BrowseItem(
                browseId: browseId,
                title: item.title,
                subtitle: item.artist,
                thumbnailUrl: item.artworkURL?.absoluteString,
                type: BrowseType.of(browseId: browseId)
            )
            router.open(AppRoute.item(page), in: tab)
        } else {
            let song = Song(
                videoId: item.id,
                title: item.title,
                artist: item.artist,
                thumbnailUrl: item.artworkURL?.absoluteString
            )
            player.playSong(song, source: QueueSource(title: shelfTitle, type: .explore))
        }
    }
}

// MARK: - Buscar: campo glass, sugerencias y resultados

private struct JoiSearchTabView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    let search: SearchModel
    @Environment(AppModel.self) private var appModel
    @Environment(AppRouter.self) private var router
    @State private var fieldText = ""

    private var pathBinding: Binding<[AppRoute]> {
        Binding(get: { router.path(for: .search) }, set: { router.setPath($0, for: .search) })
    }

    var body: some View {
        NavigationStack(path: pathBinding) {
            ZStack {
                JoiAmbientMeshLayer(palette: palette, reduceMotion: adapter.reduceAnimations)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        searchField

                        if search.isSuggesting {
                            suggestionsList
                            if search.showsTypeahead {
                                typeaheadList
                            }
                        } else if let results = search.results {
                            resultsList(results)
                        } else {
                            hintView
                        }
                    }
                    .padding(16)
                    .padding(.bottom, 120)
                }
            }
            .navigationTitle("Buscar")
            .toolbarBackground(palette.bottomRight, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationDestination(for: AppRoute.self) { route in
                RouteDestination(route: route)
            }
        }
        .task {
            // Solo el catálogo: `searchLibrary` queda en nil a propósito y el ámbito
            // siempre es `.catalog(.all)`, así que `runSearch` nunca lo toca.
            if search.catalog == nil {
                search.catalog = appModel.repository
            }
        }
        .onChange(of: search.query) { _, new in
            // Una sugerencia o una búsqueda externa escribe la consulta: el campo la sigue.
            if fieldText != new {
                fieldText = new
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.6))
            TextField("Canciones, álbumes, artistas…", text: $fieldText)
                .foregroundStyle(.white)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit { search.submit() }
                .onChange(of: fieldText) { _, new in
                    search.onQueryChange(new)
                }
            if !fieldText.isEmpty {
                Button {
                    fieldText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .joiGlass(cornerRadius: 16)
    }

    private var suggestionsList: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(search.visibleSuggestions, id: \.self) { term in
                Button {
                    search.searchFor(term)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.white.opacity(0.5))
                        Text(term)
                            .font(.subheadline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 4)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var typeaheadList: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(search.typeahead) { row in
                resultRow(row)
            }
        }
    }

    @ViewBuilder
    private func resultsList(_ results: LoadState<[SearchResult]>) -> some View {
        switch results {
        case .loading:
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity)
                .padding(.top, 32)
        case .error(let message):
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
        case .success(let rows):
            if rows.isEmpty {
                Text("Sin resultados")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        resultRow(row)
                            .onAppear { search.rowAppeared(at: index, of: rows.count) }
                        if index < rows.count - 1 {
                            Divider().background(.white.opacity(0.12))
                        }
                    }
                    if search.loadingMore {
                        ProgressView()
                            .tint(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func resultRow(_ row: SearchResult) -> some View {
        switch row {
        case .topTrack(let song), .track(let song):
            songRow(song)
        case .browse(let item):
            browseRow(item)
        }
    }

    private func songRow(_ song: Song) -> some View {
        Button {
            BrowseNavigator(app: appModel).playSearchHit(song)
        } label: {
            HStack(spacing: 12) {
                JoiArtworkView(url: song.thumbnailUrl.flatMap(URL.init(string:)), cornerRadius: 8, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(song.artist)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                Spacer()
                if let duration = song.durationText {
                    Text(duration)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }

    private func browseRow(_ item: BrowseItem) -> some View {
        Button {
            // Como `BrowseNavigator.openSearchHit`: se guarda en el historial y se abre la página,
            // pero en el path de `.search`: `router.open` a secas empuja sobre `selectedTab`,
            // que en la shell Joi no sigue a la pestaña visible.
            appModel.searchHistory.record(SearchHistoryEntity(item: item))
            router.open(AppRoute.item(item), in: .search)
        } label: {
            HStack(spacing: 12) {
                JoiArtworkView(url: item.thumbnailUrl.flatMap(URL.init(string:)), cornerRadius: 8, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }

    private var hintView: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.title)
                .foregroundStyle(.white.opacity(0.4))
            Text("Busca canciones, álbumes, artistas y listas de YouTube Music.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)
            Text("Funciona sin iniciar sesión.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
}

// MARK: - Ajustes: cuenta y toggles

private struct JoiSettingsTabView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette

    var body: some View {
        NavigationStack {
            ZStack {
                JoiAmbientMeshLayer(palette: palette, reduceMotion: adapter.reduceAnimations)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        accountSection
                        toggleSection(
                            title: "Estilo Joi Tunes y Rendimiento",
                            rows: { JoiLabeledSwitch(title: "Reducir animaciones y desenfoque", isOn: $adapter.reduceAnimations) }
                        )
                        toggleSection(
                            title: "Funciones nativas de BitChord",
                            rows: {
                                JoiLabeledSwitch(title: "AutoMix inteligente", isOn: $adapter.autoMixEnabled)
                                Divider().background(.white.opacity(0.15))
                                JoiLabeledSwitch(title: "Letras sincronizadas", isOn: $adapter.syncedLyricsEnabled)
                            }
                        )
                    }
                    .padding(16)
                    .padding(.bottom, 120)
                }
                .tint(.white)
            }
            .navigationTitle("Ajustes")
            .toolbarBackground(palette.bottomRight, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Cuenta")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
                .padding(.horizontal, 4)

            if adapter.isSignedIn {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Text(initials(for: adapter.accountName))
                            .font(.system(.headline, design: .rounded, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(.white.opacity(0.14), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(adapter.accountName ?? "YouTube Music")
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if let email = adapter.accountEmail {
                                Text(email)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.65))
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                    }

                    Button(role: .destructive) {
                        adapter.onSignOut?()
                    } label: {
                        Text("Cerrar sesión")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .joiGlass(cornerRadius: 14)
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .joiGlass(cornerRadius: 20)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Inicia sesión para ver tus listas y tu historial.")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                    Button {
                        adapter.onSignIn?()
                    } label: {
                        Text("Iniciar sesión con Google")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    Text("Inicio, novedades y búsqueda funcionan sin sesión.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(16)
                .joiGlass(cornerRadius: 20)
            }
        }
    }

    private func toggleSection<Rows: View>(title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
                .padding(.horizontal, 4)
            VStack(spacing: 0) {
                rows()
                    .font(.subheadline)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .joiGlass(cornerRadius: 20)
        }
    }

    /// Iniciales para el avatar de la cuenta (dos letras como mucho).
    private func initials(for name: String?) -> String {
        guard let name, !name.isEmpty else { return "♪" }
        let parts = name.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return String(letters).uppercased()
    }
}

// MARK: - Mini barra flotante

private struct JoiMiniBar: View {
    let track: JoiMediaItem
    let isPlaying: Bool
    let onTogglePlay: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            JoiArtworkView(url: track.artworkURL, cornerRadius: 10, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(track.artist)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }

            Spacer()

            Button(action: onTogglePlay) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
            }

            Button(action: onNext) {
                Image(systemName: "forward.fill")
                    .font(.body)
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
            }
        }
        .padding(10)
        .joiGlass(cornerRadius: 20)
    }
}


// MARK: - Interruptor con el estilo de Joi

/// El `Toggle` del sistema en iOS 26 se pinta con el material nuevo y aquí salía como una
/// mancha blanca enorme. Este es el interruptor de Joi: cápsula blanca cuando está activo,
/// bola negra dentro, y gris translúcido cuando está apagado.
struct JoiSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) { isOn.toggle() }
        } label: {
            Capsule()
                .fill(isOn ? Color.white : Color.white.opacity(0.18))
                .frame(width: 52, height: 31)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle()
                        .fill(isOn ? Color.black : Color.white)
                        .frame(width: 27, height: 27)
                        .padding(2)
                }
        }
        .buttonStyle(.plain)
    }
}

struct JoiLabeledSwitch: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.white)
            Spacer(minLength: 8)
            JoiSwitch(isOn: $isOn)
        }
        .padding(.vertical, 6)
    }
}
