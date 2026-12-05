import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'webdav.dart';

enum RepeatSetting { off, one, all }

/// 曲の取得元。webdav: NAS のフォルダを WebDAV でスキャン / dsaudio: Synology Audio Station の API /
/// filestation: NAS のフォルダを DSM の File Station でスキャン（Movie・Book と同じ。WebDAV Server 不要）
enum MusicSource { webdav, dsaudio, filestation }

class AppSettings extends ChangeNotifier {
  late SharedPreferences _p;

  /// パスワード・デバイストークンは端末内で暗号化して持つ（Android Keystore）。
  /// テストでは null（SharedPreferences のモックに入れる）
  static FlutterSecureStorage? secure = const FlutterSecureStorage();
  static const _secretKeys = ['password', 'dsDid'];

  String serverUrl = '';
  String user = '';
  String password = '';
  String musicPath = '/music';
  String obsidianPath = '';
  bool readTags = true;
  bool clicker = true; // iPod のカリカリ音
  bool haptics = true; // ホイールの振動
  /// ジャケットに重ねるオーディオビジュアライザー：off / bars（スペクトラム） / wave（波形）
  String visualizer = 'off';
  /// ホイールに、その時の操作の案内（MENU で上の階層へ・← VOLUME → など）を出す
  bool wheelGuide = true;
  /// アーティスト・アルバム・曲の一覧の先頭に、☆ お気に入りをまとめて出す
  bool favoritesFirst = true;
  /// Theta：画面の並び。auto（幅で決める。Fold の広げた画面も横並び）/ wide（いつも横並び）/ tall（いつも縦並び）
  String thetaLayout = 'auto';
  /// Theta：左のタブに文字（ARTISTS など）も出す
  bool tabLabels = false;
  bool blackBody = false;
  bool shuffle = false;
  RepeatSetting repeat = RepeatSetting.off;

  MusicSource source = MusicSource.webdav;
  String dsUrl = ''; // 例: http://nas.tailXXXX.ts.net:5000
  String dsDid = ''; // 2 段階認証のデバイストークン
  bool dsTranscode = false; // Audio Station で MP3 に変換して受け取る（回線が細いとき・非対応形式）
  /// DS audio のとき、曲のお気に入りを Audio Station の★評価と同期する。
  /// この★数以上をお気に入りとみなす（0 なら同期しない）。登録すると★5、外すと★0 にする
  int dsFavRating = 4;

  /// Theta Home の「棚」に出すもの（お気に入り・最近再生したアルバム）
  bool shelfFavorites = true;
  bool shelfRecent = true;

  /// 見た目: ipod（クリックホイール） / theta（ThetaHomeHatch の HUD）
  String skin = 'ipod';

  /// theta スキンのテーマ（シリーズの ui.skin）: system / dark / light / pop / alert / scifi / term / braun / soft / window / lcd
  String hudTheme = 'system';

  /// スキンをシリーズ（Theta Home Hatch の ui.skin）に合わせる
  bool followSeriesSkin = true;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    serverUrl = _p.getString('serverUrl') ?? '';
    user = _p.getString('user') ?? '';
    password = _p.getString('password') ?? '';
    musicPath = _p.getString('musicPath') ?? '/music';
    obsidianPath = _p.getString('obsidianPath') ?? '';
    readTags = _p.getBool('readTags') ?? true;
    clicker = _p.getBool('clicker') ?? true;
    haptics = _p.getBool('haptics') ?? true;
    visualizer = _p.getString('visualizer') ?? 'off';
    wheelGuide = _p.getBool('wheelGuide') ?? true;
    favoritesFirst = _p.getBool('favoritesFirst') ?? true;
    thetaLayout = _p.getString('thetaLayout') ?? 'auto';
    tabLabels = _p.getBool('tabLabels') ?? false;
    dsFavRating = _p.getInt('dsFavRating') ?? 4;
    shelfFavorites = _p.getBool('shelfFavorites') ?? true;
    shelfRecent = _p.getBool('shelfRecent') ?? true;
    blackBody = _p.getBool('blackBody') ?? false;
    shuffle = _p.getBool('shuffle') ?? false;
    repeat = RepeatSetting.values[(_p.getInt('repeat') ?? 0).clamp(0, 2)];
    source = MusicSource.values[(_p.getInt('source') ?? 0).clamp(0, 2)];
    dsUrl = _p.getString('dsUrl') ?? '';
    dsDid = _p.getString('dsDid') ?? '';
    dsTranscode = _p.getBool('dsTranscode') ?? false;
    skin = _p.getString('skin') ?? 'ipod';
    hudTheme = _p.getString('hudTheme') ?? 'system';
    followSeriesSkin = _p.getBool('followSeriesSkin') ?? true;
    await _loadSecrets();
  }

  Future<void> _loadSecrets() async {
    var sec = secure;
    // Linux で鍵束（Secret Service：gnome-keyring・KWallet など）が無いときは、設定ファイル
    // （~/.local/share/app.thetahatch.music、本人だけが読める）に置く
    if (sec != null && !Platform.isAndroid) {
      try {
        await sec.read(key: 'password');
      } catch (e) {
        debugPrint('secure storage unavailable: $e');
        secure = sec = null;
      }
    }
    if (sec == null) {
      password = _p.getString('password') ?? password;
      dsDid = _p.getString('dsDid') ?? dsDid;
      return;
    }
    for (final k in _secretKeys) {
      try {
        // 前の版は SharedPreferences に平文で持っていたので、暗号化した方へ移す
        final old = _p.getString(k);
        if (old != null) {
          if (old.isNotEmpty) await sec.write(key: k, value: old);
          await _p.remove(k);
        }
        final v = await sec.read(key: k) ?? '';
        if (k == 'password') password = v;
        if (k == 'dsDid') dsDid = v;
      } catch (e) {
        debugPrint('secure storage: $e');
      }
    }
  }

  bool get configured => source == MusicSource.webdav ? serverUrl.isNotEmpty : dsUrl.isNotEmpty;

  WebDavClient client() => WebDavClient(serverUrl, user, password);

  Future<void> save() async {
    await _p.setString('serverUrl', serverUrl);
    await _p.setString('user', user);
    if (secure == null) await _p.setString('password', password);
    await _p.setString('musicPath', musicPath);
    await _p.setString('obsidianPath', obsidianPath);
    await _p.setBool('readTags', readTags);
    await _p.setBool('clicker', clicker);
    await _p.setBool('haptics', haptics);
    await _p.setString('visualizer', visualizer);
    await _p.setBool('wheelGuide', wheelGuide);
    await _p.setBool('favoritesFirst', favoritesFirst);
    await _p.setString('thetaLayout', thetaLayout);
    await _p.setBool('tabLabels', tabLabels);
    await _p.setInt('dsFavRating', dsFavRating);
    await _p.setBool('shelfFavorites', shelfFavorites);
    await _p.setBool('shelfRecent', shelfRecent);
    await _p.setBool('blackBody', blackBody);
    await _p.setBool('shuffle', shuffle);
    await _p.setInt('repeat', repeat.index);
    await _p.setInt('source', source.index);
    await _p.setString('dsUrl', dsUrl);
    if (secure == null) await _p.setString('dsDid', dsDid);
    final sec = secure;
    if (sec != null) {
      try {
        await sec.write(key: 'password', value: password);
        await sec.write(key: 'dsDid', value: dsDid);
      } catch (e) {
        debugPrint('secure storage: $e');
      }
    } else if (Platform.isLinux) {
      // パスワードを設定ファイルに置いたときは、本人だけが読めるように
      try {
        final f = '${(await getApplicationSupportDirectory()).path}/shared_preferences.json';
        await Process.run('chmod', ['600', f]);
      } catch (_) {}
    }
    await _p.setBool('dsTranscode', dsTranscode);
    await _p.setString('skin', skin);
    await _p.setString('hudTheme', hudTheme);
    await _p.setBool('followSeriesSkin', followSeriesSkin);
    notifyListeners();
  }
}
