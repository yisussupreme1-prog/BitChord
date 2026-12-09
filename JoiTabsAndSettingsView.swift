import SwiftUI

struct JoiRootShellView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    @State private var palette: JoiPalette = .default
    @State private var showFullPlayer = false
    
    var body: some View {
        ZStack(alignment: .bottom) {
            TabView {
                JoiLibraryTabView(adapter: adapter, palette: palette)
                    .tabItem { Label("Biblioteca", systemImage: "square.stack.fill") }
                
                JoiExploreTabView(adapter: adapter, palette: palette)
                    .tabItem { Label("Explorar", systemImage: "sparkles") }
                
                JoiSettingsTabView(adapter: adapter, palette: palette)
                    .tabItem { Label("Ajustes", systemImage: "slider.horizontal.3") }
            }
            .tint(.white)
            
            if let track = adapter.currentItem, !showFullPlayer {
                JoiMiniBar(
                    track: track,
                    isPlaying: adapter.isPlaying,
                    onTogglePlay: { adapter.togglePlayPause() },
                    onNext: { adapter.nextTrack() }
                )
                .padding(.horizontal, 14)
                .padding(.bottom, 58)
                .onTapGesture {
                    showFullPlayer = true
                }
            }
        }
        .sheet(isPresented: $showFullPlayer) {
            JoiNowPlayingView(adapter: adapter, palette: palette, isPresented: $showFullPlayer)
        }
        .task(id: adapter.currentItem?.artworkURL) {
            palette = await JoiArtworkOptimizer.shared.palette(for: adapter.currentItem?.artworkURL)
        }
        .preferredColorScheme(.dark)
    }
}

private struct JoiLibraryTabView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    private let cols = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    
    var body: some View {
        NavigationStack {
            ZStack {
                JoiAmbientMeshLayer(palette: palette, reduceMotion: adapter.reduceAnimations)
                
                ScrollView {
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
                    .padding(16)
                    .padding(.bottom, 120)
                }
            }
            .navigationTitle("Biblioteca")
        }
    }
}

private struct JoiExploreTabView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    
    var body: some View {
        NavigationStack {
            ZStack {
                JoiAmbientMeshLayer(palette: palette, reduceMotion: adapter.reduceAnimations)
                
                List {
                    Section("Flujo y transiciones BitChord") {
                        LabeledContent("AutoMix (BPM / DJ)", value: adapter.autoMixEnabled ? "Activo" : "Desactivado")
                        LabeledContent("Letras sincronizadas", value: adapter.syncedLyricsEnabled ? "Activas" : "Desactivadas")
                    }
                    .listRowBackground(Color.white.opacity(0.08))
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Explorar")
        }
    }
}

private struct JoiSettingsTabView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    
    var body: some View {
        NavigationStack {
            ZStack {
                JoiAmbientMeshLayer(palette: palette, reduceMotion: adapter.reduceAnimations)
                
                Form {
                    Section("Estilo Joi Tunes y Rendimiento") {
                        Toggle("Reducir animaciones y desenfoque", isOn: $adapter.reduceAnimations)
                    }
                    .listRowBackground(Color.white.opacity(0.08))
                    
                    Section("Funciones nativas de BitChord") {
                        Toggle("AutoMix inteligente", isOn: $adapter.autoMixEnabled)
                        Toggle("Letras sincronizadas", isOn: $adapter.syncedLyricsEnabled)
                    }
                    .listRowBackground(Color.white.opacity(0.08))
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Ajustes")
        }
    }
}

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
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.14), lineWidth: 0.5)
        )
    }
}