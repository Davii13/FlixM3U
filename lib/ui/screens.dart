import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repo.dart';
import 'player_page.dart';
import 'widgets.dart';

void playQueue(BuildContext c, Repo repo, List<Item> q, int i) =>
    Navigator.push(c,
        MaterialPageRoute(builder: (_) => PlayerPage(repo: repo, queue: q, index: i)));

/// Rebuilds a FutureBuilder whenever the repo changes.
class RepoFuture<T> extends StatefulWidget {
  final Repo repo;
  final Future<T> Function() load;
  final Widget Function(BuildContext, T) builder;
  const RepoFuture(
      {super.key, required this.repo, required this.load, required this.builder});
  @override
  State<RepoFuture<T>> createState() => _RepoFutureState<T>();
}

class _RepoFutureState<T> extends State<RepoFuture<T>> {
  late Future<T> f = widget.load();
  void _r() => setState(() => f = widget.load());
  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_r);
  }

  @override
  void dispose() {
    widget.repo.removeListener(_r);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant RepoFuture<T> o) {
    super.didUpdateWidget(o);
    f = widget.load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
      future: f,
      builder: (c, s) => s.hasData
          ? widget.builder(c, s.data as T)
          : const Center(child: CircularProgressIndicator()));
}

// ===================== HOME =====================
class HomeShell extends StatefulWidget {
  final Repo repo;
  const HomeShell({super.key, required this.repo});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  Future<void> _import(bool folder) async {
    String? path;
    int? n;
    try {
      if (folder) {
        path = await FilePicker.getDirectoryPath();
        if (path == null) return;
        _busy();
        n = await widget.repo.importFolder(Directory(path));
      } else {
        final r = await FilePicker.pickFiles();
        if (r.isEmpty) return;
        _busy();
        n = 0;
        for (final f in r) {
          if (f.path != null) n = n! + await widget.repo.importFile(File(f.path!));
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao importar: $e')));
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$n itens importados')));
  }

  void _busy() => showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
          content: Row(children: [
        CircularProgressIndicator(),
        SizedBox(width: 20),
        Expanded(child: Text('Importando… listas grandes podem levar alguns segundos'))
      ])));

  void importMenu() => showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
                leading: const Icon(Icons.insert_drive_file),
                title: const Text('Escolher arquivo(s) .m3u'),
                onTap: () {
                  Navigator.pop(context);
                  _import(false);
                }),
            ListTile(
                leading: const Icon(Icons.folder_open),
                title: const Text('Escolher uma pasta'),
                subtitle: const Text('Importa todos os .m3u / .m3u8 dentro dela'),
                onTap: () {
                  Navigator.pop(context);
                  _import(true);
                }),
          ])));

  @override
  Widget build(BuildContext context) {
    final r = widget.repo;
    final pages = [
      HomeTab(repo: r),
      MoviesTab(repo: r),
      SeriesTab(repo: r),
      FavoritesTab(repo: r),
      PlaylistsTab(repo: r, onImport: importMenu),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('FlixM3U'), actions: [
        IconButton(
            tooltip: 'Importar M3U',
            onPressed: importMenu,
            icon: const Icon(Icons.library_add))
      ]),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.movie_outlined), label: 'Filmes'),
          NavigationDestination(icon: Icon(Icons.tv), label: 'Séries'),
          NavigationDestination(icon: Icon(Icons.favorite_border), label: 'Favoritos'),
          NavigationDestination(icon: Icon(Icons.list), label: 'Listas'),
        ],
      ),
    );
  }
}

Widget emptyMsg(String t) => Center(
    child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white60, fontSize: 16))));

Widget sectionTitle(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)));

// ===================== INÍCIO =====================
class HomeTab extends StatelessWidget {
  final Repo repo;
  const HomeTab({super.key, required this.repo});
  @override
  Widget build(BuildContext context) => RepoFuture<List<Item>>(
        repo: repo,
        load: repo.continueWatching,
        builder: (c, items) {
          return FutureBuilder<bool>(
              future: repo.hasData(),
              builder: (c, s) {
                if (s.data == false) {
                  return emptyMsg(
                      'Bem-vindo!\nToque em  +  no topo para importar seus arquivos .m3u (arquivo ou pasta).');
                }
                if (items.isEmpty) {
                  return emptyMsg(
                      'Nada em andamento ainda.\nComece um filme ou episódio e ele aparece aqui para continuar de onde parou.');
                }
                return ListView(children: [
                  sectionTitle('Continuar assistindo'),
                  SizedBox(
                    height: 210,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (c, i) {
                        final it = items[i];
                        return SizedBox(
                          width: 150,
                          child: PosterCard(
                            title: it.title,
                            subtitle: itemSubtitle(it),
                            progress: it.progress,
                            onTap: () => playQueue(c, repo, [it], 0),
                          ),
                        );
                      },
                    ),
                  ),
                ]);
              });
        },
      );
}

// ===================== FILMES =====================
class MoviesTab extends StatefulWidget {
  final Repo repo;
  const MoviesTab({super.key, required this.repo});
  @override
  State<MoviesTab> createState() => _MoviesTabState();
}

class _MoviesTabState extends State<MoviesTab> {
  String q = '';
  Timer? t;
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SearchField(onChanged: (v) {
        t?.cancel();
        t = Timer(const Duration(milliseconds: 300), () => setState(() => q = v));
      }),
      Expanded(
          child: RepoFuture<List<Item>>(
        key: ValueKey(q),
        repo: widget.repo,
        load: () => widget.repo.movies(q),
        builder: (c, items) => items.isEmpty
            ? emptyMsg('Nenhum filme encontrado.')
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: posterGrid(c),
                itemCount: items.length,
                itemBuilder: (c, i) => PosterCard(
                  title: items[i].title,
                  subtitle: itemSubtitle(items[i]),
                  progress: items[i].progress,
                  favorite: items[i].favorite,
                  onFav: () => widget.repo.toggleItemFav(items[i]),
                  onTap: () => playQueue(c, widget.repo, [items[i]], 0),
                ),
              ),
      )),
    ]);
  }
}

// ===================== SÉRIES =====================
class SeriesTab extends StatefulWidget {
  final Repo repo;
  const SeriesTab({super.key, required this.repo});
  @override
  State<SeriesTab> createState() => _SeriesTabState();
}

class _SeriesTabState extends State<SeriesTab> {
  String q = '';
  Timer? t;
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SearchField(onChanged: (v) {
        t?.cancel();
        t = Timer(const Duration(milliseconds: 300), () => setState(() => q = v));
      }),
      Expanded(
          child: RepoFuture<List<SeriesInfo>>(
        key: ValueKey(q),
        repo: widget.repo,
        load: () => widget.repo.seriesList(q),
        builder: (c, items) => items.isEmpty
            ? emptyMsg('Nenhuma série encontrada.')
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: posterGrid(c),
                itemCount: items.length,
                itemBuilder: (c, i) => seriesCard(c, widget.repo, items[i]),
              ),
      )),
    ]);
  }
}

Widget seriesCard(BuildContext c, Repo repo, SeriesInfo s) => PosterCard(
      title: s.name,
      subtitle: '${s.episodes} episódios',
      favorite: s.favorite,
      onFav: () => repo.toggleSeriesFav(s.name),
      onTap: () => Navigator.push(c,
          MaterialPageRoute(builder: (_) => SeriesPage(repo: repo, name: s.name))),
    );

class SeriesPage extends StatefulWidget {
  final Repo repo;
  final String name;
  const SeriesPage({super.key, required this.repo, required this.name});
  @override
  State<SeriesPage> createState() => _SeriesPageState();
}

class _SeriesPageState extends State<SeriesPage> {
  int? season;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: RepoFuture<List<Item>>(
          repo: widget.repo,
          load: () => widget.repo.episodes(widget.name),
          builder: (c, eps) {
            final seasons = eps.map((e) => e.season ?? 0).toSet().toList()..sort();
            final cur = season ?? seasons.first;
            final list = eps.where((e) => (e.season ?? 0) == cur).toList();
            // próximo episódio a assistir: primeiro não terminado com progresso,
            // senão o primeiro não assistido
            final resume = eps.where((e) => e.progress > 0 && !e.finished).toList();
            final next = resume.isNotEmpty
                ? resume.first
                : eps.firstWhere((e) => e.progress == 0, orElse: () => eps.first);
            return Column(children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  FilledButton.icon(
                      onPressed: () {
                        final s = (next.season ?? 0);
                        final q = eps.where((e) => (e.season ?? 0) == s).toList();
                        playQueue(c, widget.repo, q, q.indexOf(next));
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: Text(next.progress > 0
                          ? 'Continuar ${next.episodeLabel}'
                          : 'Assistir ${next.episodeLabel}')),
                  const Spacer(),
                  if (seasons.length > 1)
                    DropdownButton<int>(
                      value: cur,
                      items: seasons
                          .map((s) => DropdownMenuItem(
                              value: s, child: Text(s == 0 ? 'Episódios' : 'Temporada $s')))
                          .toList(),
                      onChanged: (v) => setState(() => season = v),
                    ),
                ]),
              ),
              Expanded(
                  child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (c, i) {
                  final e = list[i];
                  return ListTile(
                    leading: CircleAvatar(
                        backgroundColor: colorFor(widget.name),
                        child: Text('${e.episode ?? i + 1}')),
                    title: Text(e.title),
                    subtitle: e.progress > 0
                        ? LinearProgressIndicator(value: e.progress)
                        : null,
                    trailing: e.finished
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : IconButton(
                            icon: Icon(e.favorite ? Icons.favorite : Icons.favorite_border,
                                color: e.favorite ? Colors.redAccent : null),
                            onPressed: () => widget.repo.toggleItemFav(e)),
                    onTap: () => playQueue(c, widget.repo, list, i),
                  );
                },
              )),
            ]);
          },
        ),
      );
}

// ===================== FAVORITOS =====================
class FavoritesTab extends StatelessWidget {
  final Repo repo;
  const FavoritesTab({super.key, required this.repo});
  @override
  Widget build(BuildContext context) => RepoFuture<(List<Item>, List<SeriesInfo>, List<PlaylistInfo>)>(
        repo: repo,
        load: () async => (
          await repo.favoriteItems(),
          await repo.favoriteSeries(),
          (await repo.playlists()).where((p) => p.favorite).toList()
        ),
        builder: (c, d) {
          final (items, series, pls) = d;
          if (items.isEmpty && series.isEmpty && pls.isEmpty) {
            return emptyMsg('Toque no coração de um filme, série ou lista para favoritar.');
          }
          return ListView(children: [
            if (pls.isNotEmpty) ...[
              sectionTitle('Listas'),
              for (final p in pls)
                ListTile(
                    leading: const Icon(Icons.playlist_play),
                    title: Text(p.name),
                    subtitle: Text('${p.count} itens'),
                    onTap: () => Navigator.push(
                        c,
                        MaterialPageRoute(
                            builder: (_) => PlaylistPage(repo: repo, info: p)))),
            ],
            if (series.isNotEmpty) ...[
              sectionTitle('Séries'),
              _hGrid(series.map((s) => seriesCard(c, repo, s)).toList()),
            ],
            if (items.isNotEmpty) ...[
              sectionTitle('Filmes e episódios'),
              _hGrid(items
                  .map((i) => PosterCard(
                        title: i.title,
                        subtitle: itemSubtitle(i),
                        progress: i.progress,
                        favorite: true,
                        onFav: () => repo.toggleItemFav(i),
                        onTap: () => playQueue(c, repo, [i], 0),
                      ))
                  .toList()),
            ],
          ]);
        },
      );

  Widget _hGrid(List<Widget> ch) => SizedBox(
      height: 210,
      child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: ch.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => SizedBox(width: 150, child: ch[i])));
}

// ===================== LISTAS =====================
class PlaylistsTab extends StatelessWidget {
  final Repo repo;
  final VoidCallback onImport;
  const PlaylistsTab({super.key, required this.repo, required this.onImport});
  @override
  Widget build(BuildContext context) => RepoFuture<List<PlaylistInfo>>(
        repo: repo,
        load: repo.playlists,
        builder: (c, pls) => pls.isEmpty
            ? Center(
                child: FilledButton.icon(
                    onPressed: onImport,
                    icon: const Icon(Icons.library_add),
                    label: const Text('Importar arquivos M3U')))
            : ListView(children: [
                for (final p in pls)
                  ListTile(
                    leading: const Icon(Icons.playlist_play),
                    title: Text(p.name),
                    subtitle: Text('${p.count} itens'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          icon: Icon(p.favorite ? Icons.favorite : Icons.favorite_border,
                              color: p.favorite ? Colors.redAccent : null),
                          onPressed: () => repo.togglePlaylistFav(p.id)),
                      IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                                context: c,
                                builder: (_) => AlertDialog(
                                      title: Text('Remover "${p.name}"?'),
                                      content: const Text(
                                          'Remove só do app. O arquivo .m3u não é apagado.'),
                                      actions: [
                                        TextButton(
                                            onPressed: () => Navigator.pop(c, false),
                                            child: const Text('Cancelar')),
                                        FilledButton(
                                            onPressed: () => Navigator.pop(c, true),
                                            child: const Text('Remover')),
                                      ],
                                    ));
                            if (ok == true) repo.deletePlaylist(p.id);
                          }),
                    ]),
                    onTap: () => Navigator.push(
                        c,
                        MaterialPageRoute(
                            builder: (_) => PlaylistPage(repo: repo, info: p))),
                  ),
              ]),
      );
}

class PlaylistPage extends StatefulWidget {
  final Repo repo;
  final PlaylistInfo info;
  const PlaylistPage({super.key, required this.repo, required this.info});
  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  String q = '';
  Timer? t;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.info.name)),
        body: Column(children: [
          SearchField(onChanged: (v) {
            t?.cancel();
            t = Timer(const Duration(milliseconds: 300), () => setState(() => q = v));
          }),
          Expanded(
              child: RepoFuture<List<Item>>(
            key: ValueKey(q),
            repo: widget.repo,
            load: () => widget.repo.playlistItems(widget.info.id, q),
            builder: (c, items) => ListView.builder(
              itemCount: items.length,
              itemBuilder: (c, i) {
                final it = items[i];
                return ListTile(
                  title: Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: it.progress > 0
                      ? LinearProgressIndicator(value: it.progress)
                      : null,
                  trailing: IconButton(
                      icon: Icon(it.favorite ? Icons.favorite : Icons.favorite_border,
                          color: it.favorite ? Colors.redAccent : null),
                      onPressed: () => widget.repo.toggleItemFav(it)),
                  onTap: () => playQueue(c, widget.repo, items, i),
                );
              },
            ),
          )),
        ]),
      );
}
