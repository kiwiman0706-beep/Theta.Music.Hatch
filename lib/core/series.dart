import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// シリーズのハブ（Theta Home Hatch、無ければ KidsHome）とのやり取り（Android 側は Series.kt）。
/// Theta.Hatch.Series spec/THETA_SHARED_SETTINGS.md §4.0・§4.1、spec/THETA_HATCH_SPEC.md §6.1。
/// Linux にハブは無い。チャンネルは呼ばず、スキンは Theta OS の `~/.config/theta/hatch.json` から（THETA_LINUX_SPEC §4・§5）
class Series {
  static const _ch = MethodChannel('theta_music/series');
  static const repo = 'kiwiman0706-beep/Theta.Music.Hatch';

  /// 入っているハブのパッケージ名（無ければ ''）
  static Future<String> hub() async {
    if (!Platform.isAndroid) return '';
    try {
      return await _ch.invokeMethod<String>('hub') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Linux 版はビルドのときに `--dart-define=APP_VERSION=<版>` で埋め込む（release.yml）
  static const _builtVersion = String.fromEnvironment('APP_VERSION');

  static Future<String> version() async {
    if (!Platform.isAndroid) return _builtVersion;
    try {
      return await _ch.invokeMethod<String>('version') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// key → 値（ui.skin・nas.url・nas.user・nas.shareRoot…）。ハブが無い・読めないときは空
  static Future<Map<String, String>> info() async {
    if (!Platform.isAndroid) return osInfo();
    try {
      final m = await _ch.invokeMapMethod<String, List<Object?>>('info') ?? {};
      return {for (final e in m.entries) e.key: '${e.value.isEmpty ? '' : e.value.first ?? ''}'};
    } catch (e) {
      debugPrint('series info: $e');
      return {};
    }
  }

  /// 利用者が「Home Hatch の設定を使う」を選んだときだけ呼ぶ（nas.password・nas.deviceToken）
  static Future<String> secret(String key) async {
    if (!Platform.isAndroid) return '';
    return await _ch.invokeMethod<String>('secret', {'key': key}) ?? '';
  }

  /// Theta OS がスキンを書くファイル（`{"ui.skin": "aurum", "theme": "secured", "at": "…"}`）。OS のテーマを切り替えると書き換わる
  static File get osFile {
    final cfg = Platform.environment['XDG_CONFIG_HOME'];
    final base = cfg != null && cfg.isNotEmpty ? cfg : '${Platform.environment['HOME'] ?? ''}/.config';
    return File('$base/theta/hatch.json');
  }

  /// Linux：`hatch.json` の `ui.skin` だけを返す（無い・読めないときは空。ほかの値は使わない）
  static Future<Map<String, String>> osInfo() async {
    try {
      final m = jsonDecode(await osFile.readAsString());
      final skin = m is Map ? m['ui.skin'] : null;
      return skin is String && skin.isNotEmpty ? {'ui.skin': skin} : {};
    } catch (_) {
      return {};
    }
  }

  /// Linux：`hatch.json` が変わったら呼ぶ（置き換えで書かれても拾えるよう、フォルダを見る）
  static StreamSubscription<FileSystemEvent>? watchOs(void Function() onChange) {
    if (!Platform.isLinux) return null;
    final dir = osFile.parent;
    try {
      if (!dir.existsSync()) return null;
      bool hits(FileSystemEvent e) =>
          e.path.endsWith('/hatch.json') ||
          (e is FileSystemMoveEvent && (e.destination?.endsWith('/hatch.json') ?? false));
      return dir.watch().where(hits).listen((_) => onChange(), onError: (_) {});
    } catch (_) {
      return null;
    }
  }

  /// Theta OS（Nix）が入れたものか。`/nix/store/` の下から動いているなら、更新は OS の自動更新で入る
  static bool get fromNixStore => Platform.resolvedExecutable.startsWith('/nix/store/');

  /// 「シリーズに合わせる」項目を変えたら、ハブにも書く
  static Future<void> tell(String key, String value) async {
    if (!Platform.isAndroid) return; // hatch.json は Theta OS が書く。アプリからは書かない
    try {
      await _ch.invokeMethod<void>('tell', {'key': key, 'value': value});
    } catch (_) {}
  }

  /// 「更新する」：ハブに頼む（無ければ Releases ページ）。'hub' か 'browser'。
  /// Linux：Theta OS（`/nix/store/`）なら 'os'（OS の更新で入る）、ほかは Releases ページをブラウザで（tar.gz を入れ直す）
  static Future<String> requestUpdate() async {
    if (!Platform.isAndroid) {
      if (fromNixStore) return 'os';
      await openReleases();
      return 'browser';
    }
    return await _ch.invokeMethod<String>('requestUpdate') ?? '';
  }

  static Future<void> openReleases() async {
    if (!Platform.isAndroid) {
      await Process.run('xdg-open', ['https://github.com/$repo/releases/latest']).catchError((_) => ProcessResult(0, 1, '', ''));
      return;
    }
    await _ch.invokeMethod<void>('open');
  }

  /// Releases の最新の版（`v1.2.0` → `1.2.0`）。調べられなければ null
  static Future<String?> latest() async {
    try {
      final r = await http
          .get(Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
              headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return null;
      final tag = (jsonDecode(r.body) as Map)['tag_name'] as String? ?? '';
      return tag.startsWith('v') ? tag.substring(1) : tag;
    } catch (_) {
      return null;
    }
  }

  /// a が b より新しいか（1.2.10 > 1.2.9）
  static bool newer(String a, String b) {
    List<int> p(String v) => [for (final x in v.split('-').first.split('.')) int.tryParse(x) ?? 0];
    final x = p(a), y = p(b);
    for (var i = 0; i < 3; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d > 0;
    }
    return false;
  }
}
