import BitChordCore
import Canvas
import SwiftUI

struct JoiNowPlayingView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    @Binding var isPresented: Bool

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(AppModel.self) private var app
    /// El canvas de BitChord: el clip que algunas canciones traen junto a la portada.
    @State private var canvas = PlayerCanvasModel()
    @State private var swipeOffset: CGFloat = 0
    @State private var dismissOffset: CGFloat = 0
    /// La carátula "respira" mientras suena: 1.0 → 1.04 en 4 s, de ida y vuelta.
    @State private var breathing = false
    /// Y se mece muy despacio (±0.7°, 14 s), para que una portada fija no se vea congelada.
    @State private var kenBurns = false

    private var shouldReduceMotion: Bool {
        systemReduceMotion || adapter.reduceAnimations
    }

    /// Solo para las capturas de vista previa: `-joiArtwork <url>` pone una portada cuando no
    /// hay ninguna canción cargada, para poder ver el reproductor sin cuenta ni cola.
    private var previewArtwork: URL? {
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-joiArtwork"), index + 1 < args.count {
            return URL(string: args[index + 1])
        }
        return nil
    }

    /// El reproductor abierto por `-joiPlayer` sin canción: se pinta como si estuviera sonando.
    private var previewPlaying: Bool {
        adapter.currentItem == nil && ProcessInfo.processInfo.arguments.contains("-joiPlayer")
    }

    private var effectivePlaying: Bool { adapter.isPlaying || previewPlaying }

    var body: some View {
        let track = adapter.currentItem ?? JoiMediaItem(
            id: "idle",
            title: "Monster",
            artist: "Millionaire Neal",
            album: "Monster",
            artworkURL: previewArtwork,
            audioBadge: "Lossless",
            duration: 214
        )

        ZStack {
            JoiAmbientMeshLayer(palette: palette, reduceMotion: shouldReduceMotion)

            VStack(spacing: 24) {
                Capsule()
                    .fill(.white.opacity(0.3))
                    .frame(width: 38, height: 5)
                    .padding(.top, 10)

                Spacer(minLength: 6)

                ZStack {
                    JoiArtworkView(url: track.artworkURL, cornerRadius: 28, size: 300)
                    if let clip = canvas.canvas {
                        PlayerCanvasView(
                            canvas: clip,
                            isPlaying: adapter.isPlaying,
                            onRenderedChange: { canvas.rendered = $0 }
                        )
                        .frame(width: 300, height: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .allowsHitTesting(false)
                    }
                }
                    .scaleEffect(effectivePlaying ? (breathing ? 1.04 : 1.0) : 0.9)
                    .rotationEffect(.degrees(kenBurns ? 0.7 : -0.7))
                    .offset(x: swipeOffset)
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                    .animation(shouldReduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.76), value: effectivePlaying)
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                swipeOffset = value.translation.width * 0.35
                            }
                            .onEnded { value in
                                withAnimation(shouldReduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                                    swipeOffset = 0
                                }
                                if value.translation.width < -65 {
                                    adapter.nextTrack()
                                } else if value.translation.width > 65 {
                                    adapter.previousTrack()
                                }
                            }
                    )
                    .onAppear { updateBreathing(effectivePlaying) }
                    .onChange(of: adapter.isPlaying) { _, playing in
                        updateBreathing(playing)
                    }

                // Título y artista con acceso rápido tipo Joi Tunes
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center) {
                        Button {
                            adapter.onOpenArtistOrAlbum?(track)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(track.title)
                                    .font(.system(.title2, design: .rounded, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.75))
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text(track.audioBadge)
                            .font(.system(.caption2, design: .monospaced).weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .joiGlass(cornerRadius: 11)
                    }
                }
                .padding(.horizontal, 28)

                // Barra de progreso fina, como la de Joi
                VStack(spacing: 8) {
                    GeometryReader { geo in
                        let fraction = max(0, min(1, adapter.currentTime / max(track.duration, 1)))
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(.white.opacity(0.22))
                                .frame(height: 5)
                            Capsule()
                                .fill(.white)
                                .frame(width: max(6, geo.size.width * fraction), height: 5)
                        }
                        .frame(maxHeight: .infinity, alignment: .center)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let ratio = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                                    adapter.seek(to: ratio * max(track.duration, 1))
                                }
                        )
                    }
                    .frame(height: 18)

                    HStack {
                        Text(formatTime(adapter.currentTime))
                        Spacer()
                        Text(formatTime(track.duration))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.65))
                }
                .padding(.horizontal, 28)

                // Controles principales
                HStack(spacing: 42) {
                    Button { adapter.previousTrack() } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .joiGlass(cornerRadius: 24)
                    }

                    Button { adapter.togglePlayPause() } label: {
                        ZStack {
                            Circle()
                                .fill(.white)
                                .frame(width: 72, height: 72)
                            Image(systemName: adapter.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(.black)
                        }
                    }
                    .sensoryFeedback(.impact(weight: .medium), trigger: adapter.isPlaying)

                    Button { adapter.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .joiGlass(cornerRadius: 24)
                    }
                }

                Spacer(minLength: 16)
            }
        }
        .task(id: canvasKey) {
            await canvas.load(
                for: app.player.currentSong,
                allowed: canvasAllowed,
                spotifyFirst: app.settings.prioritizeSpotifyCanvas,
                lookup: app.canvas
            )
        }
        .offset(y: max(0, dismissOffset))
        .gesture(
            DragGesture()
                .onChanged { value in
                    if value.translation.height > 0 {
                        dismissOffset = value.translation.height
                    }
                }
                .onEnded { value in
                    if value.translation.height > 120 {
                        isPresented = false
                    }
                    dismissOffset = 0
                }
        )
    }

    /// Arranca o detiene la respiración de la carátula. Con movimiento reducido, nunca respira.
    private func updateBreathing(_ playing: Bool) {
        if playing && !shouldReduceMotion {
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) {
                breathing = true
            }
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
                kenBurns = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.25)) {
                breathing = false
                kenBurns = false
            }
        }
    }

    /// El interruptor de canvas y la regla de solo Wi-Fi, igual que en el reproductor nativo.
    private var canvasAllowed: Bool {
        CanvasPolicy.isAllowed(
            animatedCanvas: app.settings.animatedCanvas,
            canvasOverCellular: app.settings.canvasOverCellular,
            network: app.network.status
        )
    }

    private var canvasKey: String {
        let song = app.player.currentSong
        return "\(song?.videoId ?? "")|\(song?.albumName ?? "")|\(canvasAllowed)|\(app.settings.prioritizeSpotifyCanvas)"
    }

    private func formatTime(_ sec: TimeInterval) -> String {
        let total = max(0, Int(sec))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
