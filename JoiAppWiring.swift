import SwiftUI
import BitChordCore

/// Conecta la capa visual Joi con el reproductor real de BitChord.
///
/// El adaptador es lo único que leen las vistas Joi: la canción actual, si suena,
/// la posición, las playlists y los controles. Todo se refleja desde `PlayerController`
/// y `CollectionsStore`, así que la música sigue sonando con el motor nativo.
@MainActor
func makeJoiAdapter(player: PlayerController, store: CollectionsStore) -> BitChordPlayerAdapter {
    let adapter = BitChordPlayerAdapter()
    adapter.onTogglePlay = { player.togglePlayPause() }
    adapter.onNext = { _ = player.next() }
    adapter.onPrevious = { _ = player.previous() }
    adapter.onSeek = { player.seek(to: $0) }
    adapter.onSelectPlaylist = { item in
        Task { @MainActor in
            await store.openPage(item.id, seed: nil, type: .playlist)
            if let songs = store.page(item.id)?.songs.value, !songs.isEmpty {
                _ = player.play(songs)
            }
        }
    }
    syncJoiAdapter(adapter, player: player, store: store)
    return adapter
}

/// Refleja el estado real del reproductor en el adaptador Joi. Solo escribe lo que cambió,
/// para no refrescar las vistas sin motivo (la posición cambia 4 veces por segundo).
@MainActor
func syncJoiAdapter(_ adapter: BitChordPlayerAdapter, player: PlayerController, store: CollectionsStore) {
    if let song = player.currentSong {
        if adapter.currentItem?.id != song.videoId {
            let duration = player.duration > 0 ? player.duration : TimeInterval(song.durationMillis) / 1_000
            adapter.currentItem = JoiMediaItem(
                id: song.videoId,
                title: song.title,
                artist: song.artist,
                album: song.albumName ?? "",
                artworkURL: PlayerArtworkLoader.url(for: song),
                audioBadge: "AutoMix",
                duration: duration
            )
        }
    } else if adapter.currentItem != nil {
        adapter.currentItem = nil
    }
    if adapter.isPlaying != player.isPlaying {
        adapter.isPlaying = player.isPlaying
    }
    adapter.currentTime = player.position
    let playlists = store.playlists.map { playlist in
        JoiPlaylistItem(
            id: playlist.playlistId,
            title: playlist.title,
            subtitle: playlist.subtitle,
            artworkURL: playlist.thumbnailUrl.flatMap(URL.init(string:)),
            customTint: nil
        )
    }
    if adapter.playlists != playlists {
        adapter.playlists = playlists
    }
}
