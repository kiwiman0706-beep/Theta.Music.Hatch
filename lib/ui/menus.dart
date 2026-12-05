import 'dart:io';

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/clicker.dart';
import '../core/models.dart';
import '../core/obsidian.dart' show defaultVaultMusic;
import '../core/search.dart';
import '../core/series.dart';
import '../core/settings.dart';
import '../core/visualizer.dart';
import 'hud/skins.g.dart';
import '../core/voice.dart';
import 'dialogs.dart';
import 'screens.dart';

/// Android だけの機能（音声入力・クリック音・ビジュアライザー・振動・Theta Home との連携）。Linux 版では出さない
final _android = Platform.isAndroid;

void _play(List<Track> tracks, int i, {bool shuffle = false}) {
  services.player.playList(tracks, i, shuffle: shuffle);
  nav.showNowPlaying();
}

MenuScreen mainMenu() => MenuScreen(
      'iPod',
      () => [
        MenuItem('Music', chevron: true, onSelect: () => nav.push(musicMenu())),
        MenuItem('Favorites', chevron: true, onSelect: () => nav.push(favoritesMenu())),
        MenuItem('Search', chevron: true, onSelect: () => nav.push(searchStartMenu())),
        MenuItem('Library', chevron: true, onSelect: () => nav.push(libraryMenu())),
        MenuItem('Settings', chevron: true, onSelect: () => nav.push(settingsMenu())),
        MenuItem('Shuffle Songs', onSelect: () {
          final s = services.library.songs;
          if (s.isNotEmpty) _play(s, 0, shuffle: true);
        }),
        if (services.player.hasQueue) MenuItem('Now Playing', chevron: true, onSelect: nav.showNowPlaying),
      ],
      deps: [services.player, services.library],
      splitArt: true,
    );

List<MenuItem> _emptyHint() => [
      if (!services.settings.configured)
        MenuItem('サーバー未設定', chevron: true, onSelect: () => showServerDialog(nav.context))
      else
        MenuItem('Update Library…', chevron: true, onSelect: () => startScan(false)),
    ];

// ------------------------------------------------------------- お気に入り（中央ボタン長押しで登録）

void _favToast(bool on) => nav.toast(on ? '★ お気に入りに追加' : 'お気に入りから外しました');

MenuItem _trackItem(List<Track> list, int i) => MenuItem(
      list[i].title,
      trackPath: list[i].path,
      art: list[i].art,
      thumb: true,
      starred: services.favorites.isTrack(list[i]),
      onSelect: () => _play(list, i),
      onLong: () => _favToast(services.favorites.toggleTrack(list[i])),
    );

MenuItem _albumItem(Album al, {String? label}) => MenuItem(
      label ?? al.title,
      chevron: true,
      art: al.art,
      thumb: true,
      starred: services.favorites.isAlbum(al),
      onSelect: () => nav.push(albumMenu(al)),
      onLong: () => _favToast(services.favorites.toggleAlbum(al)),
    );

MenuItem _artistItem(Artist a) => MenuItem(
      a.name,
      chevron: true,
      art: a.albums.map((al) => al.art).firstWhere((r) => r != null, orElse: () => null),
      thumb: true,
      starred: services.favorites.isArtist(a),
      onSelect: () => nav.push(artistMenu(a)),
      onLong: () => _favToast(services.favorites.toggleArtist(a)),
    );

MenuScreen favoritesMenu() {
  final f = services.favorites;
  return MenuScreen(
    'Favorites',
    () => f.count == 0
        ? [const MenuItem('中央ボタン長押しで登録'), const MenuItem('（曲・アルバム・アーティスト）')]
        : [
            MenuItem('Shuffle Favorites', onSelect: () {
              final all = f.allTracks;
              if (all.isNotEmpty) _play(all, 0, shuffle: true);
            }),
            MenuItem('Songs', detail: '${f.tracks.length}', chevron: true,
                onSelect: () => nav.push(songsMenu(f.tracks, 'Fav Songs'))),
            MenuItem('Albums', detail: '${f.albums.length}', chevron: true,
                onSelect: () => nav.push(albumsMenu(f.albums, 'Fav Albums'))),
            MenuItem('Artists', detail: '${f.artists.length}', chevron: true,
                onSelect: () => nav.push(MenuScreen('Fav Artists', () => [for (final a in f.artists) _artistItem(a)],
                    deps: [f]))),
          ],
    deps: [f],
  );
}

// ------------------------------------------------------------- 検索（MENU 長押しで音声検索）

MenuScreen searchStartMenu() => MenuScreen('Search', () => [
      if (_android) MenuItem('Voice Search', detail: 'MENU 長押し', onSelect: voiceSearch),
      MenuItem('Type…', onSelect: () async {
        final q = await showTextSearchDialog(nav.context);
        if (q != null && q.trim().isNotEmpty) _runSearch([q]);
      }),
    ]);

Future<void> voiceSearch() async {
  if (services.library.tracks.isEmpty) {
    nav.toast('ライブラリが空です');
    return;
  }
  final ctx = nav.context;
  List<String>? alts;
  try {
    alts = await Voice.listen();
  } on VoiceUnavailable {
    // 音声入力が無い端末では文字で
    if (!ctx.mounted) return;
    final q = await showTextSearchDialog(ctx);
    alts = q == null || q.trim().isEmpty ? null : [q];
  } catch (e) {
    nav.toast('音声入力エラー: $e');
    return;
  }
  if (alts != null) _runSearch(alts);
}

void _runSearch(List<String> alts) {
  final r = searchVoice(services.library, alts);
  if (r == null) return;
  final (res, cmd) = r;
  final best = res.best;
  // 「〜をかけて」なら、いちばん当たったものをすぐ再生
  if (cmd.play && best != null) {
    final (list, i) = best.playable;
    services.player.playList(list, i, shuffle: cmd.shuffle);
    nav.showNowPlaying();
    nav.toast('再生: ${best.label}');
    return;
  }
  nav.push(searchMenu(res));
}

MenuScreen searchMenu(SearchResult r) => MenuScreen(
      r.query.isEmpty ? 'Search' : r.query,
      () => [
        if (r.best != null)
          MenuItem('Play: ${r.best!.label}', onSelect: () {
            final (list, i) = r.best!.playable;
            _play(list, i);
          }),
        if (r.isEmpty) MenuItem('見つかりません', detail: r.query),
        for (final a in r.artists) MenuItem(a.name, detail: 'Artist', chevron: true,
            starred: services.favorites.isArtist(a), onSelect: () => nav.push(artistMenu(a)),
            onLong: () => _favToast(services.favorites.toggleArtist(a))),
        for (final al in r.albums) MenuItem(al.title, detail: 'Album', chevron: true,
            starred: services.favorites.isAlbum(al), onSelect: () => nav.push(albumMenu(al)),
            onLong: () => _favToast(services.favorites.toggleAlbum(al))),
        for (var i = 0; i < r.tracks.length; i++) MenuItem(r.tracks[i].title, detail: 'Song',
            starred: services.favorites.isTrack(r.tracks[i]), onSelect: () => _play(r.tracks, i),
            onLong: () => _favToast(services.favorites.toggleTrack(r.tracks[i]))),
        MenuItem('Search Again', chevron: true, onSelect: voiceSearch),
      ],
      deps: [services.favorites, services.player],
    );

// ------------------------------------------------------------- 一覧

MenuScreen musicMenu() => MenuScreen(
      'Music',
      () => services.library.tracks.isEmpty
          ? _emptyHint()
          : [
              MenuItem('Artists', chevron: true, onSelect: () => nav.push(artistsMenu())),
              MenuItem('Albums', chevron: true,
                  onSelect: () => nav.push(albumsMenu(services.library.albums, 'Albums', pinFavorites: true))),
              MenuItem('Songs', chevron: true,
                  onSelect: () => nav.push(songsMenu(services.library.songs, 'Songs', pinFavorites: true))),
              MenuItem('Genres', chevron: true, onSelect: () => nav.push(genresMenu())),
              MenuItem('Folders', chevron: true,
                  onSelect: () => nav.push(folderMenu(services.library.root))),
            ],
      deps: [services.library],
    );

bool get _favFirst => services.settings.favoritesFirst;

MenuScreen artistsMenu() => MenuScreen(
      'Artists',
      () => [
        // 先頭に ☆ お気に入り（一覧の本体にもそのまま残る）
        if (_favFirst) for (final a in services.favorites.artists) _artistItem(a),
        for (final a in services.library.artists) _artistItem(a),
      ],
      letterIndex: true,
      deps: [services.favorites, services.player, services.settings],
    );

MenuScreen artistMenu(Artist a) => MenuScreen(
      a.name,
      () => [
        MenuItem('All Songs', chevron: true, onSelect: () => nav.push(songsMenu(a.tracks, a.name, keepOrder: true))),
        for (final al in a.albums) _albumItem(al),
      ],
      deps: [services.favorites, services.player],
    );

/// pinFavorites：先頭に ☆ お気に入りのアルバム（全部のアルバムの一覧のとき）
MenuScreen albumsMenu(List<Album> albums, String title, {bool pinFavorites = false}) => MenuScreen(
      title,
      () => [
        if (pinFavorites && _favFirst) for (final al in services.favorites.albums) _albumItem(al),
        for (final al in albums) _albumItem(al),
      ],
      letterIndex: true,
      deps: [services.favorites, services.player, services.settings],
    );

MenuScreen albumMenu(Album al) => MenuScreen(
      al.title,
      () => [for (var i = 0; i < al.tracks.length; i++) _trackItem(al.tracks, i)],
      deps: [services.favorites, services.player],
    );

/// pinFavorites：先頭に ☆ お気に入りの曲（全部の曲の一覧のとき）。押すと全部の曲の中のその曲から流す
MenuScreen songsMenu(List<Track> tracks, String title, {bool keepOrder = false, bool pinFavorites = false}) =>
    MenuScreen(
      title,
      () {
        final pinned = <MenuItem>[];
        if (pinFavorites && _favFirst) {
          final at = {for (var i = 0; i < tracks.length; i++) tracks[i].path: i};
          for (final t in services.favorites.tracks) {
            final i = at[t.path];
            if (i != null) pinned.add(_trackItem(tracks, i));
          }
        }
        return [...pinned, for (var i = 0; i < tracks.length; i++) _trackItem(tracks, i)];
      },
      letterIndex: !keepOrder,
      deps: [services.favorites, services.player, services.settings],
    );

MenuScreen genresMenu() => MenuScreen(
      'Genres',
      () => [
        for (final e in services.library.genres.entries)
          MenuItem(e.key, chevron: true, onSelect: () {
            final albums = <String, Album>{};
            for (final a in services.library.albums) {
              if (a.tracks.any((t) => (t.genre.isEmpty ? 'Unknown Genre' : t.genre) == e.key)) {
                albums[a.title + a.artist] = a;
              }
            }
            nav.push(albumsMenu(albums.values.toList(), e.key));
          }),
      ],
      letterIndex: true,
    );

MenuScreen folderMenu(String dir) {
  final (subs, files) = services.library.folderChildren(dir);
  final name = dir == services.library.root ? 'Folders' : dir.substring(dir.lastIndexOf('/') + 1);
  return MenuScreen(
    name,
    () => [
      for (final s in subs) MenuItem(s, chevron: true, onSelect: () => nav.push(folderMenu('$dir/$s'))),
      for (var i = 0; i < files.length; i++) _trackItem(files, i),
    ],
    letterIndex: true,
  );
}

// ------------------------------------------------------------- Library

void startScan(bool full) {
  if (!services.settings.configured) {
    showServerDialog(nav.context);
    return;
  }
  services.scanner.scan(full: full);
  nav.push(scanScreen());
}

InfoScreen scanScreen() => InfoScreen(
      'Library',
      (context) {
        final s = services.scanner;
        final frac = s.tagsTotal == 0 ? 0.0 : s.tagsDone / s.tagsTotal;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.running ? 'スキャン中…' : 'スキャン', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 8),
          Text('フォルダ: ${s.dirs}'),
          Text('曲: ${s.files}'),
          if (s.tagsTotal > 0) Text('タグ: ${s.tagsDone} / ${s.tagsTotal}'),
          const SizedBox(height: 8),
          IPodBar(s.running && s.tagsTotal == 0 ? 0 : (s.running ? frac : 1)),
          const SizedBox(height: 8),
          Text(s.status, maxLines: 3, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: s.error != null ? Colors.red : subColor(context))),
          const Spacer(),
          Text(s.running ? '中央ボタンでキャンセル' : 'MENU で戻る',
              style: TextStyle(fontSize: 12, color: subColor(context))),
        ]);
      },
      source: services.scanner,
      select: () {
        if (services.scanner.running) services.scanner.cancel();
      },
    );

InfoScreen exportScreen() => InfoScreen(
      'Obsidian',
      (context) {
        final o = services.obsidian;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Obsidian へ書き出し', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 8),
          Text(services.settings.obsidianPath.isEmpty ? defaultVaultMusic : services.settings.obsidianPath,
              style: TextStyle(fontSize: 12, color: subColor(context))),
          const SizedBox(height: 8),
          if (o.total > 0) Text('${o.done} / ${o.total} ノート'),
          const SizedBox(height: 8),
          IPodBar(o.total == 0 ? 0 : o.done / o.total),
          const SizedBox(height: 8),
          Text(o.status, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
        ]);
      },
      source: services.obsidian,
    );

String _ago(DateTime? t) {
  if (t == null) return '未スキャン';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 60) return '${d.inMinutes}分前';
  if (d.inHours < 24) return '${d.inHours}時間前';
  return '${d.inDays}日前';
}

MenuScreen libraryMenu() => MenuScreen(
      'Library',
      () => [
        MenuItem('Update Library', detail: _ago(services.library.scannedAt), onSelect: () => startScan(false)),
        MenuItem('Rebuild Library', onSelect: () => startScan(true)),
        MenuItem('Export to Obsidian', onSelect: () {
          services.obsidian.export();
          nav.push(exportScreen());
        }),
        // 新しい端末・入れ直したとき：Vault のノートからお気に入りを戻す
        MenuItem('Restore Favorites', onSelect: () {
          services.obsidian.restoreFavorites();
          nav.push(exportScreen());
        }),
        MenuItem('Songs', detail: '${services.library.tracks.length}'),
        MenuItem('Albums', detail: '${services.library.albums.length}'),
        MenuItem('Artists', detail: '${services.library.artists.length}'),
      ],
      deps: [services.library],
    );

// ------------------------------------------------------------- Settings

MenuScreen settingsMenu() {
  final s = services.settings;
  void save() => s.save();
  return MenuScreen(
    'Settings',
    () => [
      MenuItem('Source',
          detail: switch (s.source) { MusicSource.dsaudio => 'DS audio', MusicSource.filestation => 'File Station', _ => 'WebDAV' },
          chevron: true,
          onSelect: () => showServerDialog(nav.context)),
      MenuItem('Skin', detail: s.skin == 'theta' ? 'Theta' : 'iPod', onSelect: () {
        // iPod ⇄ Theta（シリーズのスキン。操作は同じ）
        s.skin = s.skin == 'theta' ? 'ipod' : 'theta';
        save();
      }),
      if (s.skin == 'theta') ...[
        MenuItem('Theme', detail: skinLabels[s.hudTheme]?.split('（').first ?? 'System', chevron: true,
            onSelect: () => nav.push(themeMenu())),
        MenuItem('Layout',
            detail: switch (s.thetaLayout) { 'wide' => 'Wide', 'tall' => 'Tall', _ => 'Auto' }, onSelect: () {
          // Auto（幅で決める）→ Wide（横並び）→ Tall（縦並び）
          s.thetaLayout = switch (s.thetaLayout) { 'auto' => 'wide', 'wide' => 'tall', _ => 'auto' };
          save();
        }),
        MenuItem('Tab Labels', detail: s.tabLabels ? 'On' : 'Off', onSelect: () {
          // 左のタブに文字も出す（いちばん上で MENU を押しても一時的に広がる）
          s.tabLabels = !s.tabLabels;
          save();
        }),
        MenuItem(_android ? 'Follow Home' : 'Follow Theta OS', detail: s.followSeriesSkin ? 'On' : 'Off', onSelect: () {
          // スキンを Theta Home Hatch（Linux は Theta OS の hatch.json）の ui.skin に合わせる
          s.followSeriesSkin = !s.followSeriesSkin;
          save();
          if (s.followSeriesSkin) services.syncFromHub();
        }),
      ],
      MenuItem('Shuffle', detail: s.shuffle ? 'Songs' : 'Off', onSelect: () {
        s.shuffle = !s.shuffle;
        save();
      }),
      MenuItem('Repeat', detail: switch (s.repeat) { RepeatSetting.off => 'Off', RepeatSetting.one => 'One', RepeatSetting.all => 'All' },
          onSelect: () {
        s.repeat = RepeatSetting.values[(s.repeat.index + 1) % 3];
        save();
      }),
      if (_android) MenuItem('Clicker', detail: s.clicker ? 'On' : 'Off', onSelect: () async {
        s.clicker = !s.clicker;
        save();
        // オンにしたら試しに鳴らす
        if (s.clicker && !await Clicker.test()) nav.toast('クリック音を鳴らせませんでした');
        if (s.clicker) nav.toast('クリック音はメディアの音量で鳴ります');
      }),
      if (_android) MenuItem('Visualizer',
          detail: switch (s.visualizer) { 'bars' => 'Bars', 'wave' => 'Wave', _ => 'Off' }, onSelect: () async {
        // Off → Bars（スペクトラム）→ Wave（波形）→ Off。オンにするときは録音の許可（録音はしない）
        final next = switch (s.visualizer) { 'off' => 'bars', 'bars' => 'wave', _ => 'off' };
        if (s.visualizer == 'off' && !await VisualizerFeed.requestPermission()) {
          nav.toast('ビジュアライザーには「マイク」の許可が要ります（録音はしません）');
          return;
        }
        s.visualizer = next;
        save();
      }),
      MenuItem('Favorites First', detail: s.favoritesFirst ? 'On' : 'Off', onSelect: () {
        // アーティスト・アルバム・曲の一覧の先頭に ☆ お気に入り
        s.favoritesFirst = !s.favoritesFirst;
        save();
      }),
      MenuItem('Wheel Guide', detail: s.wheelGuide ? 'On' : 'Off', onSelect: () {
        // ホイールに、その時の操作の案内を出す
        s.wheelGuide = !s.wheelGuide;
        save();
      }),
      if (_android) MenuItem('Haptics', detail: s.haptics ? 'On' : 'Off', onSelect: () {
        s.haptics = !s.haptics;
        save();
      }),
      // Theta Home の棚に出すもの
      if (_android) MenuItem('Home: Favorites', detail: s.shelfFavorites ? 'On' : 'Off', onSelect: () {
        s.shelfFavorites = !s.shelfFavorites;
        save();
      }),
      if (_android) MenuItem('Home: Recent', detail: s.shelfRecent ? 'On' : 'Off', onSelect: () {
        s.shelfRecent = !s.shelfRecent;
        save();
      }),
      if (s.source == MusicSource.dsaudio)
        MenuItem('Fav = Rating', detail: s.dsFavRating == 0 ? 'Off' : '★${s.dsFavRating}+', onSelect: () {
          // DS audio の★評価との同期: ★4以上 → ★5 だけ → 同期しない → ★3以上
          s.dsFavRating = switch (s.dsFavRating) { 4 => 5, 5 => 0, 0 => 3, _ => 4 };
          save();
        }),
      if (s.skin != 'theta')
        MenuItem('Body Color', detail: s.blackBody ? 'Black' : 'Silver', onSelect: () {
          s.blackBody = !s.blackBody;
          save();
        }),
      if (s.source == MusicSource.dsaudio)
        MenuItem('Transcode', detail: s.dsTranscode ? 'MP3' : 'Off', onSelect: () {
          s.dsTranscode = !s.dsTranscode;
          save();
        }),
      MenuItem('Read Tags', detail: s.readTags ? 'On' : 'Off', onSelect: () {
        s.readTags = !s.readTags;
        save();
      }),
      MenuItem('Obsidian Folder', detail: s.obsidianPath.isEmpty ? '既定' : null, chevron: true,
          onSelect: () => showObsidianDialog(nav.context)),
      MenuItem('Check for Updates', onSelect: () async {
        nav.toast('確認中…');
        final now = await Series.version();
        final l = await Series.latest();
        if (l == null) {
          nav.toast('新しい版を調べられませんでした');
        } else if (now.isNotEmpty && Series.newer(l, now)) {
          nav.toast(Series.fromNixStore ? '新しい版 $l があります（Theta OS の更新で入ります）' : '新しい版 $l があります（Update で更新）');
        } else {
          nav.toast('最新です（$now）');
        }
      }),
      // 更新はハブ（Theta Home Hatch）に頼む。無ければ Releases ページ（spec §6.1）
      MenuItem('Update', onSelect: () async {
        final how = await Series.requestUpdate().catchError((_) => '');
        if (how == 'browser') nav.toast('Releases ページを開きました');
        if (how == 'os') nav.toast('Theta OS の更新で入ります');
      }),
      MenuItem('About', chevron: true, onSelect: () => nav.push(aboutScreen())),
    ],
    deps: [s],
  );
}

/// Theta スキンのテーマ（シリーズの ui.skin）
MenuScreen themeMenu() {
  final s = services.settings;
  return MenuScreen(
    'Theme',
    () => [
      for (final t in skinNames)
        MenuItem(t == 'system' ? 'System（端末に合わせる）' : (skinLabels[t] ?? t), detail: s.hudTheme == t ? '●' : null,
            onSelect: () {
          s.hudTheme = t;
          // Linux：hatch.json は Theta OS だけが書くので、手で選んだら OS に合わせるのをやめる
          if (!_android) s.followSeriesSkin = false;
          s.save();
          if (s.followSeriesSkin) Series.tell('ui.skin', t); // Home にも同じスキンを
        }),
    ],
    deps: [s],
  );
}

/// 再生中のキュー（今の曲を選んだ状態で開く。前の曲も含めて全部）
MenuScreen queueMenu() {
  final p = services.player;
  final m = MenuScreen(
    'Now Playing',
    () => [
      for (var i = 0; i < p.queue.length; i++)
        MenuItem(p.queue[i].title,
            detail: p.queue[i].displayArtist,
            trackPath: p.queue[i].path,
            art: p.queue[i].art,
            thumb: true,
            starred: services.favorites.isTrack(p.queue[i]),
            onSelect: () {
              p.jumpTo(i);
              nav.showNowPlaying();
            },
            onLong: () => _favToast(services.favorites.toggleTrack(p.queue[i]))),
    ],
    deps: [p, services.favorites],
  );
  m.selected = p.index.clamp(0, p.queue.isEmpty ? 0 : p.queue.length - 1);
  return m;
}

InfoScreen aboutScreen() => InfoScreen('About', (context) {
      final l = services.library;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Theta Music Hatch', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        Text('NAS (WebDAV / DS audio) + Tailscale', style: TextStyle(fontSize: 12, color: subColor(context))),
        FutureBuilder<String>(
          future: Series.version(),
          builder: (context, v) => Text('Version: ${v.data ?? ''}'),
        ),
        const SizedBox(height: 10),
        Text('Songs: ${l.tracks.length}'),
        Text('Albums: ${l.albums.length}'),
        Text('Artists: ${l.artists.length}'),
        Text('Root: ${l.root}', maxLines: 1, overflow: TextOverflow.ellipsis),
      ]);
    });
