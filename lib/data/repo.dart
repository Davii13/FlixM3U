import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'm3u_parser.dart';
import 'models.dart';

List<ParsedEntry> _parseIsolate(String s) => parseM3u(s);

class Repo extends ChangeNotifier {
  late final Database db;

  static Future<Repo> open() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dir = await getApplicationSupportDirectory();
    final r = Repo();
    r.db = await openDatabase(
      p.join(dir.path, 'flixm3u.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE playlists(
          id INTEGER PRIMARY KEY, name TEXT UNIQUE, imported_at INTEGER)''');
        await db.execute('''CREATE TABLE items(
          id INTEGER PRIMARY KEY, playlist_id INTEGER, title TEXT, url TEXT,
          kind TEXT, grp TEXT, series_name TEXT, season INTEGER, episode INTEGER)''');
        await db.execute('CREATE INDEX i_kind ON items(kind, title)');
        await db.execute('CREATE INDEX i_series ON items(series_name, season, episode)');
        await db.execute('CREATE INDEX i_pl ON items(playlist_id)');
        await db.execute('CREATE INDEX i_url ON items(url)');
        await db.execute(
            'CREATE TABLE favorites(key TEXT PRIMARY KEY, added_at INTEGER)');
        await db.execute('''CREATE TABLE progress(url TEXT PRIMARY KEY,
          position_ms INTEGER, duration_ms INTEGER, updated_at INTEGER)''');
      },
    );
    return r;
  }

  void _changed() => notifyListeners();
  void refresh() => notifyListeners();

  // ---------- importação ----------
  /// Retorna quantidade de itens importados.
  Future<int> importFile(File f) async {
    final bytes = await f.readAsBytes();
    final text = const Utf8Decoder(allowMalformed: true).convert(bytes);
    final entries = await compute(_parseIsolate, text);
    final name = p.basenameWithoutExtension(f.path);
    await db.transaction((txn) async {
      final old = await txn.query('playlists', where: 'name=?', whereArgs: [name]);
      int pid;
      if (old.isNotEmpty) {
        pid = old.first['id'] as int;
        await txn.delete('items', where: 'playlist_id=?', whereArgs: [pid]);
      } else {
        pid = await txn.insert('playlists', {
          'name': name,
          'imported_at': DateTime.now().millisecondsSinceEpoch
        });
      }
      var batch = txn.batch();
      var n = 0;
      for (final e in entries) {
        batch.insert('items', {
          'playlist_id': pid,
          'title': e.title,
          'url': e.url,
          'kind': e.kind,
          'grp': e.group,
          'series_name': e.seriesName,
          'season': e.season,
          'episode': e.episode,
        });
        if (++n % 2000 == 0) {
          await batch.commit(noResult: true);
          batch = txn.batch();
        }
      }
      await batch.commit(noResult: true);
    });
    _changed();
    return entries.length;
  }

  Future<int> importFolder(Directory d) async {
    var total = 0;
    await for (final e in d.list(recursive: true, followLinks: false)) {
      final ext = p.extension(e.path).toLowerCase();
      if (e is File && (ext == '.m3u' || ext == '.m3u8')) {
        total += await importFile(e);
      }
    }
    return total;
  }

  // ---------- consultas ----------
  static const _sel = '''SELECT i.*, pr.position_ms, pr.duration_ms,
      (SELECT 1 FROM favorites f WHERE f.key = 'item:' || i.url) AS fav
      FROM items i LEFT JOIN progress pr ON pr.url = i.url''';

  Future<bool> hasData() async =>
      Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM playlists'))! > 0;

  Future<List<Item>> movies(String q) async {
    final r = await db.rawQuery(
        "$_sel WHERE i.kind IN ('movie','live') ${q.isEmpty ? '' : 'AND i.title LIKE ?'} ORDER BY i.title COLLATE NOCASE",
        q.isEmpty ? [] : ['%$q%']);
    return r.map(Item.fromRow).toList();
  }

  Future<List<SeriesInfo>> seriesList(String q) async {
    final r = await db.rawQuery('''SELECT series_name AS n, COUNT(*) AS c,
        (SELECT 1 FROM favorites f WHERE f.key = 'series:' || series_name) AS fav
        FROM items WHERE kind='series' AND series_name IS NOT NULL
        ${q.isEmpty ? '' : 'AND series_name LIKE ?'}
        GROUP BY series_name ORDER BY series_name COLLATE NOCASE''',
        q.isEmpty ? [] : ['%$q%']);
    return r
        .map((e) => SeriesInfo(e['n'] as String, e['c'] as int, e['fav'] != null))
        .toList();
  }

  Future<List<Item>> episodes(String series) async {
    final r = await db.rawQuery(
        '$_sel WHERE i.kind=\'series\' AND i.series_name=? ORDER BY i.season, i.episode, i.title',
        [series]);
    return r.map(Item.fromRow).toList();
  }

  Future<List<Item>> continueWatching() async {
    final r = await db.rawQuery(
        '''$_sel WHERE pr.position_ms > 5000 AND (pr.duration_ms = 0 OR pr.position_ms < pr.duration_ms * 0.95)
        GROUP BY i.url ORDER BY pr.updated_at DESC LIMIT 30''');
    return r.map(Item.fromRow).toList();
  }

  Future<List<Item>> favoriteItems() async {
    final r = await db.rawQuery(
        "$_sel WHERE fav = 1 GROUP BY i.url ORDER BY i.title COLLATE NOCASE");
    return r.map(Item.fromRow).toList();
  }

  Future<List<SeriesInfo>> favoriteSeries() async =>
      (await seriesList('')).where((s) => s.favorite).toList();

  Future<List<PlaylistInfo>> playlists() async {
    final r = await db.rawQuery('''SELECT p.id, p.name,
        (SELECT COUNT(*) FROM items WHERE playlist_id=p.id) AS c,
        (SELECT 1 FROM favorites f WHERE f.key = 'playlist:' || p.id) AS fav
        FROM playlists p ORDER BY fav DESC, p.name COLLATE NOCASE''');
    return r
        .map((e) => PlaylistInfo(
            e['id'] as int, e['name'] as String, e['c'] as int, e['fav'] != null))
        .toList();
  }

  Future<List<Item>> playlistItems(int id, String q) async {
    final r = await db.rawQuery(
        "$_sel WHERE i.playlist_id=? ${q.isEmpty ? '' : 'AND i.title LIKE ?'} ORDER BY i.id",
        q.isEmpty ? [id] : [id, '%$q%']);
    return r.map(Item.fromRow).toList();
  }

  Future<void> deletePlaylist(int id) async {
    await db.delete('items', where: 'playlist_id=?', whereArgs: [id]);
    await db.delete('playlists', where: 'id=?', whereArgs: [id]);
    await db.delete('favorites', where: 'key=?', whereArgs: ['playlist:$id']);
    _changed();
  }

  // ---------- favoritos ----------
  Future<void> toggleFav(String key) async {
    final ex = await db.query('favorites', where: 'key=?', whereArgs: [key]);
    if (ex.isEmpty) {
      await db.insert('favorites',
          {'key': key, 'added_at': DateTime.now().millisecondsSinceEpoch});
    } else {
      await db.delete('favorites', where: 'key=?', whereArgs: [key]);
    }
    _changed();
  }

  Future<void> toggleItemFav(Item i) => toggleFav('item:${i.url}');
  Future<void> toggleSeriesFav(String n) => toggleFav('series:$n');
  Future<void> togglePlaylistFav(int id) => toggleFav('playlist:$id');

  // ---------- progresso ----------
  Future<int> positionOf(String url) async {
    final r = await db.query('progress', where: 'url=?', whereArgs: [url]);
    if (r.isEmpty) return 0;
    final pos = r.first['position_ms'] as int;
    final dur = r.first['duration_ms'] as int;
    if (dur > 0 && pos > dur * 0.95) return 0; // já terminou: recomeça
    return pos;
  }

  Future<void> saveProgress(String url, int posMs, int durMs,
      {bool notify = false}) async {
    await db.insert(
        'progress',
        {
          'url': url,
          'position_ms': posMs,
          'duration_ms': durMs,
          'updated_at': DateTime.now().millisecondsSinceEpoch
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
    if (notify) _changed();
  }

  Future<void> clearProgress(String url) async {
    await db.delete('progress', where: 'url=?', whereArgs: [url]);
    _changed();
  }
}
