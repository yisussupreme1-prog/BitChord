import BitChordCore
import SwiftUI

/// The window's root: builds the app once and hands it to every view through the environment.
///
/// In the unit-test host no app is built (tests construct what they exercise), so a test run
/// never starts the engine, restores a queue or talks to the network.
struct RootView: View {
    // `AppModel.current` first: a widget button, Siri or CarPlay may have started the app in the
    // background before any window existed (SystemAppAccess), and there must be one app, not two.
    @State private var model: AppModel? = RootView.isUnitTestHost ? nil : (AppModel.current ?? AppModel.live())

    /// XCTest injects its configuration into the host app's environment; UI tests don't (their
    /// runner is a separate process), so they get the real app.
    static var isUnitTestHost: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    var body: some View {
        if let model {
            AppShell(model: model)
        } else {
            Color(.systemBackground)
        }
    }
}

/// The running app: the Joi shell as the main screen, wired to the real player, with the theme
/// and language, deep links, and the scene lifecycle.
struct AppShell: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(OnboardingScreen.doneKey) private var onboardingDone = false
    @State private var onboardingPresented = false
    @State private var pendingSignIn = false
    @State private var joiAdapter: BitChordPlayerAdapter?

    var body: some View {
        Group {
            if let joiAdapter {
                JoiRootShellView(adapter: joiAdapter)
            } else {
                Color(.systemBackground)
            }
        }
            .id(model.languageRevision)
            .environment(model)
            .environment(model.router)
            .environment(model.player)
            .environment(model.settings)
            .environment(model.likeState)
            .environment(model.searchHistory)
            // Theme.kt: System follows the device; Light and Dark force it on every screen,
            // presented sheets included.
            .preferredColorScheme(model.settings.themeMode.colorScheme)
            // The in-app language (LanguageBundle): number formats and right-to-left mirroring.
            .environment(\.locale, LanguageBundle.locale)
            .environment(\.layoutDirection, LanguageBundle.layoutDirection)
            .onOpenURL { url in model.open(url) }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                if let url = activity.webpageURL { model.open(url) }
            }
            .onChange(of: scenePhase) { _, phase in
                model.scenePhaseChanged(phase)
            }
            .task { model.start() }
            .task {
                // First run only: users upgrading with an active account or queue skip onboarding.
                guard !onboardingDone else { return }
                do {
                    try await Task.sleep(for: .milliseconds(700))
                } catch {
                    return
                }
                if model.accounts.isSignedIn || model.player.currentSong != nil || model.player.hasNext {
                    onboardingDone = true
                } else {
                    onboardingPresented = true
                }
            }
            .task {
                // Joi: build the adapter wired to the real player and load the user's playlists.
                let store = CollectionsStore.shared(for: model)
                let adapter = makeJoiAdapter(player: model.player, store: store)
                joiAdapter = adapter
                await store.loadPlaylistsIfNeeded()
                syncJoiAdapter(adapter, player: model.player, store: store)
            }
            .onChange(of: model.player.currentSong) { _, _ in
                if let joiAdapter { syncJoiAdapter(joiAdapter, player: model.player, store: CollectionsStore.shared(for: model)) }
            }
            .onChange(of: model.player.isPlaying) { _, _ in
                if let joiAdapter { syncJoiAdapter(joiAdapter, player: model.player, store: CollectionsStore.shared(for: model)) }
            }
            .onChange(of: model.player.position) { _, _ in
                if let joiAdapter { syncJoiAdapter(joiAdapter, player: model.player, store: CollectionsStore.shared(for: model)) }
            }
            .onChange(of: CollectionsStore.shared(for: model).playlists) { _, _ in
                if let joiAdapter { syncJoiAdapter(joiAdapter, player: model.player, store: CollectionsStore.shared(for: model)) }
            }
            .fullScreenCover(
                isPresented: $onboardingPresented,
                onDismiss: {
                    if pendingSignIn {
                        pendingSignIn = false
                        model.router.present(.googleSignIn)
                    }
                }
            ) {
                OnboardingScreen {
                    pendingSignIn = true
                }
                .environment(model)
                .environment(model.router)
                .environment(model.settings)
                .preferredColorScheme(model.settings.themeMode.colorScheme)
                .environment(\.locale, LanguageBundle.locale)
                .environment(\.layoutDirection, LanguageBundle.layoutDirection)
            }
    }
}
