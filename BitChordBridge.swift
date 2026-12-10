import SwiftUI
import Observation
import BitChordCore

struct JoiMediaItem: Identifiable, Equatable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let artworkURL: URL?
    let audioBadge: String // Ej. "AAC 256", "Lossless", "AutoMix"
    let duration: TimeInterval
    /// Browse id cuando el ítem es una colección (álbum, playlist, artista) y no una canción.
    /// Nil para canciones. Es lo que decide el tap: reproducir o abrir la página.
    let browseId: String?

    init(
        id: String,
        title: String,
        artist: String,
        album: String,
        artworkURL: URL?,
        audioBadge: String,
        duration: TimeInterval,
        browseId: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.artworkURL = artworkURL
        self.audioBadge = audioBadge
        self.duration = duration
        self.browseId = browseId
    }

    /// Un ítem de estante del feed como ítem Joi, con la misma prioridad que
    /// `BrowseNavigator.openCard`: si es canción se reproduce, si es colección se abre.
    /// La canción gana cuando el estante trae videoId y browseId a la vez.
    init(shelfItem: ShelfItem) {
        if let song = shelfItem.shelfSong {
            self.id = song.videoId
            self.title = song.title
            self.artist = song.artist
            self.album = ""
            self.artworkURL = song.thumbnailUrl.flatMap(URL.init(string:))
            self.audioBadge = ""
            self.duration = 0
            self.browseId = nil
        } else if let page = shelfItem.shelfBrowseItem {
            self.id = page.browseId
            self.title = page.title
            self.artist = page.subtitle
            self.album = ""
            self.artworkURL = page.thumbnailUrl.flatMap(URL.init(string:))
            self.audioBadge = ""
            self.duration = 0
            self.browseId = page.browseId
        } else {
            // Sin videoId ni browseId: no se puede reproducir ni abrir; el estante lo descarta.
            self.id = shelfItem.title
            self.title = shelfItem.title
            self.artist = shelfItem.subtitle
            self.album = ""
            self.artworkURL = shelfItem.thumbnailUrl.flatMap(URL.init(string:))
            self.audioBadge = ""
            self.duration = 0
            self.browseId = nil
        }
    }
}

struct JoiPlaylistItem: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let artworkURL: URL?
    let customTint: Color?
}

/// Una sección del feed de inicio (invitado o con cuenta), ya convertida a ítems Joi.
/// El id es el título: `HomeFeedModel` deduplica estantes por título, así que es único en la página.
/// Los ítems sin videoId ni browseId no se pueden tocar y se descartan.
struct JoiGuestShelf: Identifiable, Equatable {
    let id: String
    let title: String
    let items: [JoiMediaItem]

    init(shelf: HomeShelf) {
        self.id = shelf.title
        self.title = shelf.title
        self.items = shelf.items.compactMap { item in
            guard item.shelfSong != nil || item.shelfBrowseItem != nil else { return nil }
            return JoiMediaItem(shelfItem: item)
        }
    }
}

/// Un botón de estado de ánimo o género de Explorar, listo para dibujar.
struct JoiMoodItem: Identifiable, Hashable {
    /// `MoodGenre.id`: browseId|params, único por categoría.
    let id: String
    let title: String
    let thumbnailUrl: URL?
    /// Color de franja ARGB del servidor (`leftStripeColor`), nil si no vino.
    let stripeColor: UInt32?
    let browseId: String
    let params: String?

    init(mood: MoodGenre) {
        self.id = mood.id
        self.title = mood.title
        self.thumbnailUrl = mood.thumbnailUrl.flatMap(URL.init(string:))
        self.stripeColor = mood.stripeColor
        self.browseId = mood.browseId
        self.params = mood.params
    }
}

/// Una sección de Explorar (p. ej. "Estados de ánimo y géneros") con sus botones.
struct JoiExploreSection: Identifiable, Equatable {
    let title: String
    let items: [JoiMoodItem]

    var id: String { title }

    init(section: MoodGenreSection) {
        self.title = section.title
        self.items = section.items.map(JoiMoodItem.init(mood:))
    }
}

@Observable
final class BitChordPlayerAdapter {
    var currentItem: JoiMediaItem?
    var isPlaying: Bool = false
    var currentTime: TimeInterval = 0
    var autoMixEnabled: Bool = true
    var syncedLyricsEnabled: Bool = true
    var reduceAnimations: Bool = false
    var playlists: [JoiPlaylistItem] = []
    /// Sesión de YouTube Music activa (la sincroniza `syncJoiAdapter`).
    var isSignedIn: Bool = false
    /// Nombre y correo de la identidad activa (`YouTubeAccountManager.account`), nil sin sesión.
    var accountName: String?
    var accountEmail: String?

    // Conecta estos cierres (closures) a tu ViewModel / AudioEngine de BitChord
    var onTogglePlay: (() -> Void)?
    var onNext: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onSeek: ((TimeInterval) -> Void)?
    var onOpenArtistOrAlbum: ((JoiMediaItem) -> Void)?
    var onSelectPlaylist: ((JoiPlaylistItem) -> Void)?
    /// Abre el inicio de sesión con Google (lo cablea `makeJoiAdapter`).
    var onSignIn: (() -> Void)?
    /// Cierra la sesión actual (lo cablea `makeJoiAdapter`).
    var onSignOut: (() -> Void)?

    func togglePlayPause() {
        isPlaying.toggle()
        onTogglePlay?()
    }

    func nextTrack() {
        onNext?()
    }

    func previousTrack() {
        onPrevious?()
    }

    func seek(to seconds: TimeInterval) {
        currentTime = max(0, min(seconds, currentItem?.duration ?? seconds))
        onSeek?(currentTime)
    }
}
