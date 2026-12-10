// Three-step first-run onboarding flow covering app highlights, Listen Together nickname, and Google sign-in.

import BitChordCore
import SwiftUI

/// First-run welcome screen shown once on launch and replayable from About & Developer in Settings.
struct OnboardingScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage(OnboardingScreen.doneKey) private var done = false

    @State private var step = 0
    @State private var name = ""
    @FocusState private var nameFocused: Bool

    var onSignInRequested: (() -> Void)?

    static let doneKey = "onboarding_done"

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch step {
                case 0:
                    welcomePage
                case 1:
                    namePage
                default:
                    connectPage
                }
            }
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 28)
            .transition(
                .asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                )
            )

            pageDots
                .padding(.bottom, 24)
        }
        .background(backdrop)
        .animation(.smooth(duration: 0.35), value: step)
        .onAppear { name = model.partyStore.nickname }
        .interactiveDismissDisabled()
    }

    // MARK: - Pages

    private var welcomePage: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 20)
            Image(systemName: "waveform")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 104, height: 104)
                .background(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.16),
                            Color.white.opacity(0.05),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 32, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
                .accessibilityHidden(true)

            Text("Millones de canciones, como deben sonar")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 16) {
                featureRow(
                    "dot.radiowaves.left.and.right",
                    "Dolby Atmos y Hi-Res Lossless",
                    "Audio espacial de Apple y reproducción sin pérdida, ajustados a tus audífonos."
                )
                featureRow(
                    "shuffle",
                    "AutoMix que mezcla como DJ",
                    "Ecos, loops y cortes al ritmo, no un simple fundido."
                )
                featureRow(
                    "quote.bubble",
                    "Letras palabra por palabra",
                    "Letras sincronizadas y traducidas, alineadas con lo que estás escuchando."
                )
                featureRow(
                    "person.2",
                    "Escuchar juntos",
                    "Inicia una fiesta y escuchen la misma canción, sincronizados, con tus amigos."
                )
            }
            .padding(.top, 6)

            Spacer(minLength: 12)
            primaryButton("Empezar") { step = 1 }
        }
    }

    private var namePage: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 20)
            Image(systemName: "person.crop.circle")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.white.opacity(0.62))
                .accessibilityHidden(true)

            Text("¿Cómo te llamamos?")
                .font(.title.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            TextField("Tu nombre", text: $name)
                .textFieldStyle(.plain)
                .font(.title3)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.vertical, 14)
                .padding(.horizontal, 18)
                .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .focused($nameFocused)
                .submitLabel(.next)
                .onSubmit(saveNameAndContinue)

            Text("Tus amigos lo verán cuando escuchen juntos. Puedes cambiarlo después en Ajustes.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)

            Spacer(minLength: 12)
            primaryButton("Siguiente", action: saveNameAndContinue)
            backButton
        }
        .onAppear { nameFocused = true }
    }

    private var connectPage: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 20)
            Image(systemName: "music.note.house")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.white.opacity(0.62))
                .accessibilityHidden(true)

            Text("Conecta tu cuenta de YouTube Music")
                .font(.title.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text("Trae tu biblioteca, playlists y mixes, e inicia una fiesta de Escuchar juntos con tus amigos.")
                .font(.body)
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)

            Spacer(minLength: 12)
            if model.accounts.isSignedIn {
                primaryButton("Listo") { finish() }
            } else {
                primaryButton("Iniciar sesión con Google") {
                    done = true
                    dismiss()
                    onSignInRequested?()
                }
                Button("Ahora no") { finish() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white.opacity(0.62))
                    .padding(.vertical, 6)
            }
            backButton
        }
    }

    // MARK: - Components

    private func featureRow(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(.white)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
        }
        .buttonStyle(MonochromeCapsuleButtonStyle(horizontalPadding: 20, verticalPadding: 12))
    }

    private var backButton: some View {
        Button("Atrás") { step = max(0, step - 1) }
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.62))
            .font(.callout)
            .padding(.bottom, 4)
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { index in
                Capsule()
                    .fill(index == step ? Color.white : Color.white.opacity(0.30))
                    .frame(width: index == step ? 18 : 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Paso \(step + 1) de 3")
    }

    private var backdrop: some View {
        ZStack {
            JoiAmbientMeshLayer(palette: .default, reduceMotion: true)
            LinearGradient(
                colors: [Color.black.opacity(0.10), Color.black.opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }

    private func saveNameAndContinue() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            model.partyStore.setNickname(trimmed)
        }
        nameFocused = false
        step = 2
    }

    private func finish() {
        done = true
        dismiss()
    }
}
