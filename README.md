# FlixM3U

Aplicativo Flutter para **organizar e assistir vídeos a partir de arquivos de playlist M3U / M3U8**, com uma interface inspirada em serviços de streaming (filmes, séries, favoritos e continuar assistindo).

> 🚧 **Projeto em andamento.** Funcionalidades podem mudar, e ainda há bugs e itens a implementar. Sugestões e feedback são bem-vindos.

## Funcionalidades

- Importação de um ou vários arquivos `.m3u` / `.m3u8`, ou de uma pasta inteira
- Parser tolerante de M3U (ignora tags desconhecidas e entradas sem URL), executado em isolate para não travar a interface com listas grandes
- Classificação automática do conteúdo em **filmes**, **séries** e **canais ao vivo**, com base na URL
- Detecção de temporada e episódio (padrão `S01E02`) e agrupamento dos episódios por série
- Abas de navegação: **Início**, **Filmes**, **Séries**, **Favoritos** e **Listas**
- Favoritos
- Retomada de onde parou, com barra de progresso por item
- Gerenciamento das listas importadas (visualizar e remover)
- Persistência local dos dados em SQLite
- Player de vídeo baseado em [media_kit](https://pub.dev/packages/media_kit)

## Plataformas

| Plataforma | Status |
|---|---|
| Android | Suportado |
| Windows | Suportado (requer Visual Studio com a carga "Desenvolvimento para desktop com C++") |
| Web | **Não suportado** (usa SQLite nativo e `dart:io`) |

## Tecnologias

- [Flutter](https://flutter.dev) / Dart
- [media_kit](https://pub.dev/packages/media_kit) e `media_kit_video`: reprodução de vídeo
- [sqflite](https://pub.dev/packages/sqflite) e `sqflite_common_ffi`: banco de dados local
- [file_picker](https://pub.dev/packages/file_picker): seleção de arquivos e pastas
- `path_provider` e `path`

## Como executar

Pré-requisitos: [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado e `flutter doctor` sem erros para a plataforma escolhida.

```bash
git clone <url-do-repositorio>
cd flixm3u
flutter pub get
flutter run
```

Escolha o dispositivo (Windows ou um Android conectado/emulador) quando solicitado.

### Gerar o APK

```bash
flutter build apk --split-per-abi
```

Os arquivos ficam em `build/app/outputs/flutter-apk/`. Para a maioria dos celulares atuais, use `app-arm64-v8a-release.apk`.

### Ícone do app

O ícone é gerado com o [flutter_launcher_icons](https://pub.dev/packages/flutter_launcher_icons) a partir de `assets/icon/`. Para regenerar após alterar as imagens:

```bash
dart run flutter_launcher_icons
```

## Estrutura do projeto

```
lib/
├── main.dart            # ponto de entrada
├── data/
│   ├── m3u_parser.dart  # leitura e classificação das entradas M3U
│   ├── models.dart      # modelos (Item, PlaylistInfo, SeriesInfo...)
│   └── repo.dart        # acesso ao banco SQLite
└── ui/
    ├── screens.dart     # telas e abas
    ├── player_page.dart # tela do player
    └── widgets.dart     # componentes reutilizáveis
```

## Próximos passos

- [ ] Busca de conteúdo
- [ ] Suporte a metadados e capas (`tvg-logo`)
- [ ] Melhorias no player e nos controles
- [ ] Suporte a mais plataformas

## Aviso

O FlixM3U é apenas um **player**. Ele não fornece, hospeda nem distribui conteúdo. Use somente listas e conteúdos que você tenha o direito de acessar.
