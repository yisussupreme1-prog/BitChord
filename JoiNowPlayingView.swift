import SwiftUI

struct JoiNowPlayingView: View {
    @Bindable var adapter: BitChordPlayerAdapter
    let palette: JoiPalette
    @Binding var isPresented: Bool

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @State private var swipeOffset: CGFloat = 0
    @State private var dismissOffset: CGFloat = 0
    /// La carátula "respira" mientras suena: 1.0 → 1.04 en 4 s, de ida y vuelta.
    @State private var breathing = false

    private var shouldReduceMotion: Bool {
        systemReduceMotion || adapter.reduceAnimations
    }

    var body: some View {
        let track = adapter.currentItem ?? JoiMediaItem(
            id: "idle",
            title: "Sin reproducción activa",
            artist: "Elige una pista en BitChord",
            album: "Biblioteca",
            artworkURL: nil,
            audioBadge: "BitChord",
            duration: 1
        )

        ZStack {
            JoiAmbientMeshLayer(palette: palette, reduceMotion: shouldReduceMotion)

            VStack(spacing: 24) {
                Capsule()
                    .fill(.white.opacity(0.3))
                    .frame(width: 38, height: 5)
                    .padding(.top, 10)

                Spacer(minLength: 6)

                JoiArtworkView(url: track.artworkURL, cornerRadius: 28, size: 300)
                    .scaleEffect(adapter.isPlaying ? (breathing ? 1.04 : 1.0) : 0.9)
                    .offset(x: swipeOffset)
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                    .animation(shouldReduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.76), value: adapter.isPlaying)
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
                    .onAppear { updateBreathing(adapter.isPlaying) }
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

                // Barra de progreso
                VStack(spacing: 6) {
                    Slider(
                        value: Binding(
                            get: { adapter.currentTime },
                            set: { adapter.seek(to: $0) }
                        ),
                        in: 0...max(track.duration, 1)
                    )
                    .tint(.white)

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
        } else {
            withAnimation(.easeOut(duration: 0.25)) {
                breathing = false
            }
        }
    }

    private func formatTime(_ sec: TimeInterval) -> String {
        let total = max(0, Int(sec))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
