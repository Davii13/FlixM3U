import 'dart:io';
import 'package:flixm3u/data/m3u_parser.dart';
void main() {
  for (final f in ['filmes_01','series_01','series_03']) {
    final t = File('C:/Users/davin/Desktop/iptv_dividido/$f.m3u').readAsStringSync();
    final sw = Stopwatch()..start();
    final e = parseM3u(t);
    final names = e.where((x)=>x.kind=='series').map((x)=>x.seriesName).toSet();
    print('$f: ${e.length} itens, ${names.length} séries, ${sw.elapsedMilliseconds}ms; ex: ${e[1].title} | ${e[1].kind} | ${e[1].seriesName} S${e[1].season}E${e[1].episode}');
  }
}
