import SwiftUI
import Observation

struct JoiMediaItem: Identifiable, Equatable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let artworkURL: URL?
    let audioBadge: String // Ej. "AAC 256", "Lossless", "AutoMix"
    let duration: TimeInterval
}

struct JoiPlaylistItem: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let artworkURL: URL?
    let customTint: Color?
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
    
    // Conecta estos cierres (closures) a tu ViewModel / AudioEngine de BitChord
    var onTogglePlay: (() -> Void)?
    var onNext: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onSeek: ((TimeInterval) -> Void)?
    var onOpenArtistOrAlbum: ((JoiMediaItem) -> Void)?
    var onSelectPlaylist: ((JoiPlaylistItem) -> Void)?
    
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