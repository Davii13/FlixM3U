import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../data/models.dart';
import '../data/repo.dart';

String fmt(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String t(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${t(m)}:${t(s)}' : '${t(m)}:${t(s)}';
}

class PlayerPage extends StatefulWidget {
  final Repo repo;
  final List<Item> queue; // fila (episódios) – próximo episódio automático
  final int index;
  const PlayerPage(
      {super.key, required this.repo, required this.queue, required this.index});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final Player player = Player();
  late final VideoController video = VideoController(player);
  final focus = FocusNode();
  final subs = <StreamSubscription>[];
  late int index = widget.index;
  Item get item => widget.queue[index];

  bool showUi = true, playing = false, buffering = true, hasError = false;
  Duration pos = Duration.zero, dur = Duration.zero;
  double speed = 1.0;
  double? dragValue;
  Timer? hideTimer, saveTimer;
  String? resumeMsg;

  bool get mobile => Platform.isAndroid || Platform.isIOS;

  @override
  void initState() {
    super.initState();
    if (mobile) {
      SystemChrome.setPreferredOrientations(
          [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    subs.addAll([
      player.stream.playing.listen((v) {
        setState(() => playing = v);
        if (!v) _save();
      }),
      player.stream.buffering.listen((v) => setState(() => buffering = v)),
      player.stream.position.listen((v) => setState(() => pos = v)),
      player.stream.duration.listen((v) => setState(() => dur = v)),
      player.stream.error.listen((e) => setState(() => hasError = true)),
      player.stream.completed.listen((c) async {
        if (c) {
          await _save(finished: true);
          if (index + 1 < widget.queue.length) _go(index + 1);
        }
      }),
    ]);
    saveTimer = Timer.periodic(const Duration(seconds: 5), (_) => _save());
    _open();
  }

  Future<void> _open() async {
    hasError = false;
    final start = await widget.repo.positionOf(item.url);
    if (start > 0) {
      resumeMsg = 'Continuando de ${fmt(Duration(milliseconds: start))}';
      Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => resumeMsg = null);
      });
    }
    await player.open(
        Media(item.url, start: start > 0 ? Duration(milliseconds: start) : null));
    _poke();
  }

  Future<void> _save({bool finished = false}) async {
    if (dur.inMilliseconds <= 0 && !finished) return;
    final d = dur.inMilliseconds;
    await widget.repo
        .saveProgress(item.url, finished ? d : pos.inMilliseconds, d);
  }

  Future<void> _go(int i) async {
    await _save();
    setState(() {
      index = i;
      pos = Duration.zero;
      dur = Duration.zero;
    });
    await _open();
  }

  void _poke() {
    setState(() => showUi = true);
    hideTimer?.cancel();
    hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && playing) setState(() => showUi = false);
    });
  }

  void _seekBy(int sec) {
    var t = pos + Duration(seconds: sec);
    if (t < Duration.zero) t = Duration.zero;
    if (dur > Duration.zero && t > dur) t = dur;
    player.seek(t);
    _poke();
  }

  @override
  void dispose() {
    _save();
    hideTimer?.cancel();
    saveTimer?.cancel();
    for (final s in subs) {
      s.cancel();
    }
    player.dispose();
    focus.dispose();
    if (mobile) {
      SystemChrome.setPreferredOrientations([]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    widget.repo.refresh(); // atualiza "continuar assistindo"
    super.dispose();
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.mediaPlayPause) {
      player.playOrPause();
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _seekBy(10);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _seekBy(-10);
    } else if (k == LogicalKeyboardKey.keyF) {
      toggleFullscreen(context);
    } else if (k == LogicalKeyboardKey.keyN && index + 1 < widget.queue.length) {
      _go(index + 1);
    } else if (k == LogicalKeyboardKey.keyM) {
      player.setVolume(player.state.volume > 0 ? 0 : 100);
    } else if (k == LogicalKeyboardKey.escape) {
      if (isFullscreen(context)) {
        exitFullscreen(context);
      } else {
        Navigator.pop(context);
      }
    } else {
      return KeyEventResult.ignored;
    }
    _poke();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final total = dur.inMilliseconds.toDouble();
    final cur = (dragValue ?? pos.inMilliseconds.toDouble())
        .clamp(0.0, total > 0 ? total : 1.0);
    return Focus(
      focusNode: focus,
      autofocus: true,
      onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: MouseRegion(
          onHover: (_) => _poke(),
          cursor: showUi ? MouseCursor.defer : SystemMouseCursors.none,
          child: Stack(fit: StackFit.expand, children: [
            Video(controller: video, controls: NoVideoControls),
            // gestos: toque alterna UI, toque duplo nas laterais = ±10s
            Row(children: [
              Expanded(
                  child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => showUi ? setState(() => showUi = false) : _poke(),
                onDoubleTap: () => _seekBy(-10),
              )),
              Expanded(
                  child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => showUi ? setState(() => showUi = false) : _poke(),
                onDoubleTap: () => player.playOrPause(),
              )),
              Expanded(
                  child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => showUi ? setState(() => showUi = false) : _poke(),
                onDoubleTap: () => _seekBy(10),
              )),
            ]),
            if (buffering && !hasError)
              const Center(child: CircularProgressIndicator()),
            if (hasError)
              Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.white70),
                const SizedBox(height: 8),
                const Text('Não foi possível reproduzir este item.',
                    style: TextStyle(color: Colors.white70)),
                TextButton(onPressed: _open, child: const Text('Tentar de novo')),
              ])),
            if (resumeMsg != null)
              Positioned(
                  bottom: 110,
                  left: 0,
                  right: 0,
                  child: Center(
                      child: Chip(
                          avatar: const Icon(Icons.history, size: 18),
                          label: Text(resumeMsg!)))),
            AnimatedOpacity(
              opacity: showUi ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: IgnorePointer(ignoring: !showUi, child: _controls(cur, total)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _controls(double cur, double total) {
    final hasNext = index + 1 < widget.queue.length;
    final hasPrev = index > 0;
    return Container(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black87, Colors.transparent, Colors.black87],
              stops: [0, .5, 1])),
      child: SafeArea(
        child: Column(children: [
          Row(children: [
            const BackButton(color: Colors.white),
            Expanded(
                child: Text(item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 16))),
            PopupMenuButton<double>(
              tooltip: 'Velocidade',
              icon: const Icon(Icons.speed, color: Colors.white),
              initialValue: speed,
              onSelected: (v) {
                setState(() => speed = v);
                player.setRate(v);
              },
              itemBuilder: (_) => [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
                  .map((v) => PopupMenuItem(value: v, child: Text('${v}x')))
                  .toList(),
            ),
            if (!mobile)
              IconButton(
                  icon: const Icon(Icons.fullscreen, color: Colors.white),
                  onPressed: () => toggleFullscreen(context)),
          ]),
          const Spacer(),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(
                iconSize: 36,
                color: Colors.white,
                onPressed: hasPrev ? () => _go(index - 1) : null,
                icon: const Icon(Icons.skip_previous)),
            IconButton(
                iconSize: 40,
                color: Colors.white,
                onPressed: () => _seekBy(-10),
                icon: const Icon(Icons.replay_10)),
            IconButton(
                iconSize: 64,
                color: Colors.white,
                onPressed: () {
                  player.playOrPause();
                  _poke();
                },
                icon: Icon(playing
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_filled)),
            IconButton(
                iconSize: 40,
                color: Colors.white,
                onPressed: () => _seekBy(10),
                icon: const Icon(Icons.forward_10)),
            IconButton(
                iconSize: 36,
                color: Colors.white,
                onPressed: hasNext ? () => _go(index + 1) : null,
                icon: const Icon(Icons.skip_next)),
          ]),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Text(fmt(Duration(milliseconds: cur.toInt())),
                  style: const TextStyle(color: Colors.white)),
              Expanded(
                  child: Slider(
                value: cur,
                max: total > 0 ? total : 1,
                onChanged: total > 0 ? (v) => setState(() => dragValue = v) : null,
                onChangeEnd: (v) {
                  player.seek(Duration(milliseconds: v.toInt()));
                  setState(() => dragValue = null);
                  _poke();
                },
              )),
              Text(fmt(dur), style: const TextStyle(color: Colors.white)),
            ]),
          ),
        ]),
      ),
    );
  }
}
