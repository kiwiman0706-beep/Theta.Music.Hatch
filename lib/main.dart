import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import 'app.dart';
import 'core/media_handler.dart';
import 'core/series.dart';
import 'core/shelf.dart';
import 'ui/hud/hud_theme.dart';
import 'ui/screens.dart' show nav;
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Linux：再生は libmpv（media_kit）、「再生中」は MPRIS（デスクトップのメディア操作）
  if (Platform.isLinux) JustAudioMediaKit.ensureInitialized(linux: true);
  services = await Services.create();
  // Android の「再生中」（通知・ロック画面・Bluetooth・Android Auto）。Linux は MPRIS
  await _initAudioService();
  await applyOrientation();
  services.settings.addListener(applyOrientation);
  runApp(const ThetaMusicApp());
  // スキンはシリーズ（Theta Home Hatch の ui.skin）に合わせる
  services.syncFromHub();
  AppLifecycleListener(onResume: services.syncFromHub);
  // Linux：Theta OS のテーマを切り替えたら（~/.config/theta/hatch.json）合わせ直す
  Series.watchOs(services.syncFromHub);
  // Theta Home の棚から押されたら、そのアルバム・アーティストを再生
  ShelfWriter.listen((kind, key) {
    final r = ShelfWriter.resolve(services.library, services.favorites, kind, key);
    if (r == null) return;
    services.player.playList(r.$1, 0, shuffle: r.$2);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        nav.showNowPlaying();
      } catch (_) {}
    });
  });
}

/// Linux でセッションの D-Bus が無い（MPRIS を出せない）ときも、再生はできるように起動を続ける
Future<void> _initAudioService() async {
  try {
    await AudioService.init(
      builder: () => MediaHandler(services.player, services.library, services.favorites, services.recents,
          services.art, services.settings),
      config: AudioServiceConfig(
        // Linux では MPRIS の名前（D-Bus の名前に使うので空白なし）
        androidNotificationChannelId: Platform.isLinux ? 'ThetaMusicHatch' : 'app.thetahatch.music.playback',
        androidNotificationChannelName: '再生中',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        artDownscaleWidth: 512,
        artDownscaleHeight: 512,
      ),
    );
  } catch (e) {
    if (Platform.isAndroid) rethrow;
    debugPrint('audio_service: $e');
  }
}

/// 画面の向き：iPod はクリックホイールの形なので縦に固定、Theta は縦横どちらでも（タブレットの横向き）
String? _orientationFor;
Future<void> applyOrientation() async {
  final skin = services.settings.skin;
  if (skin == _orientationFor) return;
  _orientationFor = skin;
  if (!Platform.isAndroid) return;
  await SystemChrome.setPreferredOrientations(skin == 'theta' ? const [] : const [DeviceOrientation.portraitUp]);
}

class ThetaMusicApp extends StatelessWidget {
  const ThetaMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = services.settings;
    // スキンを切り替えたときだけ作り直す
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        if (s.skin == 'theta') {
          return MaterialApp(
            key: const ValueKey('theta'),
            title: 'Theta Music Hatch',
            debugShowCheckedModeBanner: false,
            theme: hudMaterialTheme(paletteFor(s.hudTheme, Brightness.light)),
            darkTheme: hudMaterialTheme(paletteFor(s.hudTheme, Brightness.dark)),
            themeMode: ThemeMode.system,
            home: const IPodShell(theta: true),
          );
        }
        return MaterialApp(
          key: const ValueKey('ipod'),
          title: 'Theta Music Hatch',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: const Color(0xFF1C66D0), useMaterial3: true),
          home: const IPodShell(),
        );
      },
    );
  }
}
