import 'package:dart_ytmusic_api/types.dart';

/// Thumbnail YouTube Music kecil (60px) dibesarkan supaya tajam.
String bigThumb(String url, {int size = 544}) {
  if (url.isEmpty) return url;
  final i = url.indexOf('=w');
  if (i > 0 && url.contains('googleusercontent')) {
    return '${url.substring(0, i)}=w$size-h$size-l90-rj';
  }
  return url;
}

class Track {
  final String id; // videoId
  final String title;
  final String artist;
  final String album;
  final String thumb;
  final int durationSec;

  const Track({
    required this.id,
    required this.title,
    required this.artist,
    this.album = '',
    this.thumb = '',
    this.durationSec = 0,
  });

  factory Track.fromSong(SongDetailed s, {String fallbackThumb = ''}) => Track(
        id: s.videoId,
        title: s.name,
        artist: s.artist.name,
        album: s.album?.name ?? '',
        thumb: s.thumbnails.isNotEmpty ? s.thumbnails.last.url : fallbackThumb,
        durationSec: s.duration ?? 0,
      );

  factory Track.fromVideo(VideoDetailed v) => Track(
        id: v.videoId,
        title: v.name,
        artist: v.artist.name,
        thumb: v.thumbnails.isNotEmpty ? v.thumbnails.last.url : '',
        durationSec: v.duration ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'thumb': thumb,
        'dur': durationSec,
      };

  factory Track.fromJson(Map<String, dynamic> m) => Track(
        id: m['id'] as String,
        title: m['title'] as String? ?? '',
        artist: m['artist'] as String? ?? '',
        album: m['album'] as String? ?? '',
        thumb: m['thumb'] as String? ?? '',
        durationSec: (m['dur'] as num?)?.toInt() ?? 0,
      );

  @override
  bool operator ==(Object other) => other is Track && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class SearchBundle {
  final List<Track> songs;
  final List<ArtistDetailed> artists;
  final List<AlbumDetailed> albums;
  final List<PlaylistDetailed> playlists;
  const SearchBundle(this.songs, this.artists, this.albums, this.playlists);

  bool get isEmpty =>
      songs.isEmpty && artists.isEmpty && albums.isEmpty && playlists.isEmpty;
}

String fmtDur(int sec) {
  final m = sec ~/ 60;
  final s = sec % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
