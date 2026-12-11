import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import 'data/repo.dart';
import 'ui/screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final repo = await Repo.open();
  runApp(FlixApp(repo: repo));
}

class FlixApp extends StatelessWidget {
  final Repo repo;
  const FlixApp({super.key, required this.repo});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FlixM3U',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            brightness: Brightness.dark,
            colorSchemeSeed: Colors.redAccent,
            scaffoldBackgroundColor: const Color(0xFF101014),
            useMaterial3: true),
        home: HomeShell(repo: repo),
      );
}
