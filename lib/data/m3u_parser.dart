import 'models.dart';

final _attr = RegExp(r'([\w-]+)="([^"]*)"');
final _ep = RegExp(r'^(.*?)\s*[Ss](\d{1,3})\s*[Ee](\d{1,4})');

/// Parser tolerante: ignora tags desconhecidas, linhas em branco e
/// EXTINF sem URL. Roda em isolate (use `compute`).
List<ParsedEntry> parseM3u(String content) {
  final out = <ParsedEntry>[];
  String? title;
  String? group;
  for (final raw in content.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      group = null;
      for (final m in _attr.allMatches(line)) {
        if (m.group(1)!.toLowerCase() == 'group-title') group = m.group(2);
      }
      // vírgula que separa o nome (fora das aspas)
      var inQ = false, idx = -1;
      for (var i = 0; i < line.length; i++) {
        final c = line[i];
        if (c == '"') inQ = !inQ;
        if (c == ',' && !inQ) {
          idx = i;
          break;
        }
      }
      title = idx >= 0 ? line.substring(idx + 1).trim() : '';
    } else if (line.startsWith('#')) {
      continue;
    } else if (title != null) {
      final url = line;
      final lower = url.toLowerCase();
      String kind = 'live';
      if (lower.contains('/movie/')) {
        kind = 'movie';
      } else if (lower.contains('/series/')) {
        kind = 'series';
      }
      String? sName;
      int? s, e;
      if (kind == 'series') {
        final m = _ep.firstMatch(title);
        if (m != null) {
          sName = m.group(1)!.trim();
          s = int.parse(m.group(2)!);
          e = int.parse(m.group(3)!);
        }
        sName = (sName == null || sName.isEmpty) ? (group ?? title) : sName;
      }
      out.add(ParsedEntry(title.isEmpty ? url : title, url, kind, group,
          sName, s, e));
      title = null;
    }
  }
  return out;
}
