class Item {
  final int id;
  final int playlistId;
  final String title;
  final String url;
  final String kind; // movie | series | live
  final String? seriesName;
  final int? season;
  final int? episode;
  final bool favorite;
  final int positionMs;
  final int durationMs;

  Item({
    required this.id,
    required this.playlistId,
    required this.title,
    required this.url,
    required this.kind,
    this.seriesName,
    this.season,
    this.episode,
    this.favorite = false,
    this.positionMs = 0,
    this.durationMs = 0,
  });

  factory Item.fromRow(Map<String, Object?> r) => Item(
        id: r['id'] as int,
        playlistId: r['playlist_id'] as int,
        title: r['title'] as String,
        url: r['url'] as String,
        kind: r['kind'] as String,
        seriesName: r['series_name'] as String?,
        season: r['season'] as int?,
        episode: r['episode'] as int?,
        favorite: (r['fav'] as int? ?? 0) == 1,
        positionMs: (r['position_ms'] as int?) ?? 0,
        durationMs: (r['duration_ms'] as int?) ?? 0,
      );

  double get progress =>
      durationMs <= 0 ? 0 : (positionMs / durationMs).clamp(0.0, 1.0);
  bool get finished => durationMs > 0 && progress > 0.95;

  String get episodeLabel => (season != null && episode != null)
      ? 'T$season  E$episode'
      : title;
}

class PlaylistInfo {
  final int id;
  final String name;
  final int count;
  final bool favorite;
  PlaylistInfo(this.id, this.name, this.count, this.favorite);
}

class SeriesInfo {
  final String name;
  final int episodes;
  final bool favorite;
  SeriesInfo(this.name, this.episodes, this.favorite);
}

class ParsedEntry {
  final String title, url, kind;
  final String? group, seriesName;
  final int? season, episode;
  ParsedEntry(this.title, this.url, this.kind, this.group, this.seriesName,
      this.season, this.episode);
}
