import 'package:flutter/material.dart';

import '../data/models.dart';

Color colorFor(String s) {
  final h = s.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0xFFFFFF);
  return HSLColor.fromAHSL(1, (h % 360).toDouble(), .45, .28).toColor();
}

class PosterCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final double progress;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback? onFav;
  const PosterCard({
    super.key,
    required this.title,
    this.subtitle,
    this.progress = 0,
    this.favorite = false,
    required this.onTap,
    this.onFav,
  });

  @override
  Widget build(BuildContext context) {
    final c = colorFor(title);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c, Color.alphaBlend(Colors.black54, c)]),
        ),
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title.isEmpty ? '?' : title[0].toUpperCase(),
                      style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: Colors.white54)),
                  const Spacer(),
                  Text(title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white60)),
                ]),
          ),
          if (onFav != null)
            Positioned(
              right: 0,
              top: 0,
              child: IconButton(
                  iconSize: 20,
                  onPressed: onFav,
                  icon: Icon(favorite ? Icons.favorite : Icons.favorite_border,
                      color: favorite ? Colors.redAccent : Colors.white54)),
            ),
          if (progress > 0)
            Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(10)),
                  child: LinearProgressIndicator(
                      value: progress, minHeight: 4, color: Colors.redAccent),
                )),
        ]),
      ),
    );
  }
}

SliverGridDelegate posterGrid(BuildContext c) =>
    const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 170,
        childAspectRatio: 0.72,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12);

class SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;
  const SearchField({super.key, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: TextField(
          onChanged: onChanged,
          decoration: InputDecoration(
              hintText: 'Buscar…',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              isDense: true,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none)),
        ),
      );
}

String itemSubtitle(Item i) =>
    i.progress > 0 && !i.finished ? '${(i.progress * 100).round()}% assistido' : '';
