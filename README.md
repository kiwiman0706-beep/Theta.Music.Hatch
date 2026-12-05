# Theta Music Hatch

Tailscale 経由で NAS の音楽を再生する Android 音楽プレーヤー（Flutter）。Theta Hatch シリーズの 1 つ（アプリ ID `app.thetahatch.music`。シリーズ共通の決まりは [Theta.Hatch.Series](https://github.com/kiwiman0706-beep/Theta.Hatch.Series)）。
見た目は **iPod classic 風（クリックホイール）** と **ThetaHomeHatch 風（HUD・右端の縦タブ）** を切り替えられます。

## 仕組み

```
スマホ (Tailscale VPN ON)
  └─ Theta Music Hatch ── WebDAV (HTTP) ──> NAS (Tailscale IP / MagicDNS)
                                       └─ /music/Artist/Album/*.flac ...
```

- **接続**（設定で切り替え）
  - **WebDAV**: NAS のフォルダを直接スキャン（Synology なら「WebDAV Server」パッケージ、HTTP 5005）。Audio Station 不要
  - **DS audio**: Synology Audio Station の Web API（DS audio と同じ `SYNO.AudioStation.*`）で曲の一覧・再生・カバーを取得。
    スキャン不要で、タグは NAS 側のもの。ログインは ThetaHomeHatch と同じ手順（`SYNO.API.Info` → `SYNO.API.Auth`、
    2 段階認証は初回だけコード入力 → デバイストークンで次から不要）。必要なら MP3 に変換して受け取れます
  - **File Station**: DSM の File Station API（`SYNO.FileStation.List`・`Download`）で NAS のフォルダを直接スキャン・再生（Theta Movie Hatch・Book Hatch と同じ）。
    WebDAV Server も Audio Station も要らず、ログインは DS audio と同じ（2 段階認証・デバイストークン、Home から NAS の設定を受け取れる）。
    スキャン・タグ・ジャケットの読み方は WebDAV と同じ（タグは Range で頭と最後だけ取り寄せる）
  - Tailscale がトンネルを暗号化するので HTTP でも通信内容は保護されます
- **再生**: just_audio (ExoPlayer) で NAS から直接ストリーミング。バックグラウンド再生・ロック画面操作対応。
  通信が切れた場合は同じ位置から最大 3 回自動で再接続。
- **ライブラリ**: アプリ内で独自スキャン → 端末内 `library.json` にキャッシュ。
  - フォルダを PROPFIND で巡回し、各ファイルのタグ部分だけ Range 取得して読む（ファイル全体はダウンロードしない）
  - 対応タグ: MP3 (ID3v1/v2.2–2.4, Shift_JIS 自動判定), FLAC (Vorbis Comment), M4A/AAC (iTunes タグ)
  - タグが無い場合はフォルダ構成 `Artist/Album/01 Title.ext`（`Disc 1/` 等も考慮）から推測
  - **棚**：Music のフォルダ直下に `▶` で始まるフォルダ（`▶邦楽` など）があれば、その中だけを読む（Theta Movie Hatch と同じ。棚が無ければ全部）。`_` で始まるフォルダと `▶ミュージックビデオ` は曲として読まない（Theta.Hatch.Series の `spec/THETA_LIBRARY_SPEC.md` §4・§4.1）
  - **整理の記録**：`<共有フォルダ>/_整理の記録/<日時>.csv`（`元の場所,新しい場所,理由`。Theta Movie Hatch と同じ形）を読んで、場所で覚えている曲のお気に入りを新しい場所に付け替える（スキャンのたびに、まだ当てていない記録だけ）。整理の決まりは [`docs/naming-convention.md`](docs/naming-convention.md)
  - アート: 埋め込み画像（Range 取得）か `cover.jpg` / `folder.jpg` 等
  - 2 回目以降は**差分スキャン**（サイズ・更新日時が変わったファイルだけ読み直し）
- **Obsidian 連携**: Library → Export to Obsidian で、NAS 上の Vault フォルダに Markdown を書き出し
  （WebDAV のときは WebDAV、DS audio のときは File Station API で書き込み）
  - `Albums/<Artist> - <Album>.md`（frontmatter: artist/album/year/genre/tracks + 曲リスト表）
  - `Artists/<Artist>.md`（アルバムへの `[[wikilink]]`）
  - `Music Library.md`（インデックス）と一覧 `アルバム.base`・`アーティスト.base`（Obsidian Bases）
  - 再書き出ししても、自動生成区間の外に書いたメモや frontmatter に追加した独自キー（`rating:` など）は保持

## お気に入り・音声検索

- **お気に入り**：曲・アルバム・アーティストを ★ で登録（端末内の `favorites.json`。ライブラリを更新しても、
  WebDAV / DS audio を切り替えても同じ曲なら残る）。お気に入りだけを通しで再生・シャッフルもできる。
  Obsidian に書き出すと `favorite: true` と `#music/favorite` が付き、曲の表には ★ が付く
  - **DS audio のときの曲は、Audio Station / DS audio の★評価と同期**（`SYNO.AudioStation.Song` の `setrating`）。
    ★4 以上をお気に入りとみなし、登録すると★5、外すと★0 を NAS に書く（しきい値は ★3+ / ★4+ / ★5 / 同期しない から選べる）。
    DS audio や Audio Station で付けた評価もそのまま反映される。アルバム・アーティストは端末内だけ
    （Audio Station のピン留め API は一覧の取得しか確認できていないため）
- **音声検索**：Android の音声入力（Google の音声入力画面）で話す。アプリにマイクの権限は要らない
  - 「宇多田ヒカルをかけて」「Radiohead をシャッフルで再生」→ いちばん近いものをすぐ再生
  - 「サカナクション」だけなら検索結果を出す。「アーティストの曲名」の言い方もできる
  - かな/カナ・全角/半角・大文字小文字・空白の違いは無視。音声入力の候補（最大 5 つ）から、いちばん当たるものを選ぶ
  - 漢字の読みや、英語名をカタカナで認識された場合（「レディオヘッド」→ Radiohead）は当たらないことがある

| 操作 | iPod スキン | Theta スキン（ホイールは iPod と同じ） |
|---|---|---|
| お気に入りに登録・解除 | 中央ボタン長押し（行の長押しも可） | 同じ |
| お気に入りを見る | Favorites | 左のタブの FAVS |
| 音声検索 | MENU 長押し、または Search → Voice Search | MENU 長押し、または左のタブの SEARCH |

## Android の再生中・Android Auto・ビジュアライザー

- 通知・ロック画面・Bluetooth から操作できる（audio_service）。ジャケットは `content://app.thetahatch.music.art/…`（キャッシュの画像だけを読み取りで出す）
- Android Auto：お気に入り・最近再生・アーティスト・アルバム・全曲シャッフル、音声の「〇〇を再生」（アプリの検索）。Play ストア以外から入れたアプリは、Android Auto のデベロッパー設定で「提供元不明のアプリ」を許可すると出る
- ビジュアライザー：設定 → Visualizer（Bars／Wave）。ジャケットに重ねる。Android の Visualizer を使うので「マイク」の許可が要る（録音はしない）

## 見た目（スキン）

| スキン | 内容 |
|---|---|
| iPod | 上に液晶、下にクリックホイール。Settings → Skin で切り替え |
| Theta | iPod と同じ操作（リスト・クリックホイール・MENU で戻る）を、シリーズのスキン（HUD）の見た目で。横向き（タブレット・Fold の広げた画面）は左にタブ付きのリスト、右に再生中の曲とホイール（設定 → Layout で Auto・Wide・Tall）。左のタブは設定 → Tab Labels で文字付きに（いちばん上の階層ではタブが左側いっぱいに広がり、モードの一覧の代わりになる）。縦向きは上にリスト、下に再生中の曲とホイール。テーマはシリーズのスキン 15 種（SYSTEM・DARK・LIGHT・POP・ALERT・SCI-FI・TERMINAL・BRAUN・SOFT・WINDOW・LCD・DUSK・NOTE・GAZEE・AURUM。配色は Theta.Hatch.Series の `skins.json`）。既定は Theta Home Hatch のスキンに合わせる。設定 → Skin・Theme で切り替え |

Theta スキンの書体 Oswald・Share Tech Mono は SIL Open Font License（`docs/licenses`）。

## 操作（iPod スキンのクリックホイール）

| 操作 | 動作 |
|---|---|
| リングをなぞる | スクロール（Now Playing、Theta では再生中のパネルにフォーカスがあるときは音量） |
| 中央ボタン | 決定（Now Playing・再生中のパネルではシークに切り替え）。長押しでお気に入り |
| MENU | 戻る（Android の戻るボタンでも可）。Theta では再生中 → リスト、モードのいちばん上 → モードの一覧（☆ Favorites が先頭）→ 左のタブを文字付きに広げる（いちばん上ではタブだけでモードを選ぶ）→ 再生中。長押しで音声検索 |
| （設定） | Clicker：カリカリ音、Haptics：振動を、それぞれオン・オフ |
| ▶❚❚ | 再生/一時停止 |
| ◀◀ / ▶▶ | 前/次の曲、長押しで巻き戻し/早送り |

リストの項目は直接タップでも選択できます。

## セットアップ

1. NAS: WebDAV を有効化（Synology: パッケージセンター → WebDAV Server → HTTP 5005）
   または Audio Station が動いていれば DS audio 方式でそのまま使えます
2. スマホ: Tailscale アプリで VPN を ON
3. APK をインストールして起動 → 接続先を設定
   - WebDAV: URL `http://<NASのTailscale IP または MagicDNS名>:5005`、Music フォルダ `/music`
   - DS audio: URL `http://<同上>:5000`（ポート省略可）、2 段階認証を使っていれば初回だけコード
   - 「接続テスト」で OK を確認
4. ライブラリを更新（iPod: Library → Update Library / Theta: LIBRARY → UPDATE）

## Linux 版

Releases の `ThetaMusicHatch-<版>-linux-x64.tar.gz`（x64）。展開して中の `theta_music` を起動する。決まりは Theta.Hatch.Series の `spec/THETA_LINUX_SPEC.md`。

```
ThetaMusicHatch-<版>/
  theta_music  data/  lib/
  share/app.thetahatch.music.desktop
  share/app.thetahatch.music.png      （512×512）
```

（移行のあいだ、1.10.0 の名前の写し `share/theta-music-hatch.desktop`・`.png` も入れている。Theta OS のパッケージが新しい名前に移ったら消す）

- **要るもの**（tar.gz には入れていない）
  - リンクしているもの（`readelf -d` の NEEDED）：GTK 3 一式（`libgtk-3`・`libgdk-3`・`libgdk_pixbuf-2.0`・`libpango-1.0`・`libpangocairo-1.0`・`libcairo`・`libcairo-gobject`・`libatk-1.0`・`libharfbuzz`・`libfontconfig`・`libepoxy`・`libglib-2.0`・`libgobject-2.0`・`libgio-2.0`）、`libsecret-1`、`libz`、`libstdc++`
  - **起動してから探すもの（dlopen）**：`libmpv.so.2`（なければ `libmpv.so.1`・`libmpv.so`）。Debian/Ubuntu `sudo apt install libmpv2`、Fedora `mpv-libs`
  - `lib/libdartjni.so` が求める `libjvm.so` は Android 用で、Linux では読まない（Nix で包むときは無視してよい）
- **ID**：GTK のアプリ ID（Wayland の app_id）・`.desktop`・アイコンはすべて `app.thetahatch.music`。`.desktop` の `Exec=` はコマンド名だけ（入れる側で書き換える）。手で入れるなら `Exec` を展開先のフルパスにして `~/.local/share/applications/` へ、アイコンを `~/.local/share/icons/` へ
- **窓**：初めは 1100×760。幅 640 前後でも収まる。Hyprland・sway では GTK の帯を描かない（帯と × は Theta OS の hyprbars）
- **操作**：↑↓ がホイール、Enter が中央ボタン（Shift+Enter で長押し）、Esc・Backspace が MENU、Space が ▶❚❚、←→ が前・次の曲、/ が検索。マウスでも操作できる
- **MPRIS**：デスクトップのメディア操作・メディアキーから（セッションの D-Bus が無ければ出ないが、再生はできる）
- **設定・秘密**：設定は `~/.local/share/app.thetahatch.music/`。パスワードは鍵束（gnome-keyring・KWallet）。鍵束が無いときだけ設定ファイルに置き、本人だけ読める（600）ようにする
- **スキン**：設定 → Follow Theta OS が On なら、Theta OS の `~/.config/theta/hatch.json` の `ui.skin` に合わせる（起動時と、ファイルが変わったとき）。Theme を手で選ぶと Off になる
- Android だけの機能（音声入力・クリック音・ビジュアライザー・振動・Theta Home との連携・棚）は出さず、呼ばない
- **更新**：アプリは自分を書き換えない。Theta OS（`/nix/store/` から動いているとき）は「Theta OS の更新で入ります」、ほかは Releases ページを開く。Theta OS は Release の tar.gz を `pkgs/theta-music-hatch` で包むので、**ファイル名と中身の形を変えるときは theta-os-by-nix も直す**
- 手元でビルド：`sudo apt install ninja-build libgtk-3-dev libmpv-dev libsecret-1-dev` → `flutter build linux --release`（`build/linux/x64/release/bundle`）

## ミュージックビデオ（予定）

2026-11-19 に決めた方針（正本は Theta.Hatch.Series の `spec/THETA_LIBRARY_SPEC.md` §4.1）。

- ミュージックビデオ（PV・MV、ライブ映像の 1 曲分、YouTube の MV）は NAS の **`music` に置き、このアプリで視聴・管理する**。Theta Movie Hatch・8Tube では扱わない
- 置き場所：`music/▶ミュージックビデオ/<アーティスト>/<アーティスト> - <曲名> (<年>).mp4`＋`.nfo`（Kodi・Jellyfin の musicvideo 形式）＋`-thumb.jpg`。アーティストの表記は曲のアルバムアーティストのフォルダと同じにし、アーティスト名と曲名で曲と結び付ける
- 1.7.2 では曲として読まないだけ。**動画の再生・曲との結び付けは後の版**
- 仮置きの `music/_ミュージックビデオ/`（8Tube から移した物）は、ローカルの Claude に整理してもらう（決まり `docs/naming-convention.md`、頼む文 `docs/PROMPT_LOCAL_ORGANIZE.md`）

## シリーズとの連携

- **ダウンロード・更新**：[Releases](https://github.com/kiwiman0706-beep/Theta.Music.Hatch/releases/latest)（`ThetaMusicHatch-<版>.apk`、Linux 版は `ThetaMusicHatch-<版>-linux-x64.tar.gz`）。更新は Theta Home Hatch（または KidsHome）に頼む（設定の「更新する」。ハブが無ければ Releases を開く）。このアプリはインストールの権限を持たない
- **共通設定**：同じ端末の Theta Home Hatch から、スキン（`ui.skin`）と NAS の接続先・パスワード・デバイストークンを受け取れる（接続設定の「Theta Home Hatch の NAS の設定を使う」。パスワードなどは選んだときだけ）
- **Home の棚**：`content://app.thetahatch.music.theta/shelf` にお気に入りと最近再生したアルバムを出す（押すと再生）。共通鍵のアプリだけが読める
- **Obsidian**：既定の書き出し先はシリーズの Theta Vault（NAS の `Obsidian/Theta Vault/Music/`）。**置き場所の決まりは `music/_Theta Vault/Music/`（ライブラリと同じ共有フォルダ。2026-11-20、`docs/naming-convention.md` §7）**。既定は後の版で変える。一覧は `.base`

## ビルド

```bash
flutter pub get
flutter test
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
```

- **Release**：`pubspec.yaml` の版を上げ、`docs/releases/v<版>.md` を書いて `main` に push すると、`.github/workflows/release.yml` がタグ `v<版>` と Release を作る（シリーズ共通の鍵で署名、パッケージ名・版・鍵を確認）
- **署名**：CI は Secret 4 つ（`ANDROID_KEYSTORE_B64`・`ANDROID_KEYSTORE_PASSWORD`・`ANDROID_KEY_ALIAS`・`ANDROID_KEY_PASSWORD`）。手元では `android/key.properties`（Git 管理外）。どちらも無ければデバッグ鍵（ハブからは入らず、Home の棚も読めない）
- 作業ブランチの push では `build-apk.yml` がデバッグ鍵の APK と Linux 版を Artifacts に置く。Release にも Linux 版（`--dart-define=APP_VERSION=<版>` で版を埋め込む）を一緒に置く
- **スキン**：色は Theta.Hatch.Series の `design/skins/skins.json` から生成（`python tool/gen_skins.py <skins.json>` → `lib/ui/hud/skins.g.dart`）

## 結合テスト（任意）

```bash
pip install wsgidav cheroot mutagen
# WebDAV: /music と /vault を公開する WebDAV を立ててから
DAV_URL=http://127.0.0.1:8765 DAV_USER=u DAV_PASS=p flutter test test/dav_integration_test.dart

# DS audio: 実際の NAS か、DSM の API を真似たテストサーバー（test/fake_dsm.py、--otp で 2 段階認証あり）
python3 test/fake_dsm.py <音楽フォルダ> <書き出し先フォルダ> 5000 --otp &
DS_URL=127.0.0.1:5000 DS_USER=u DS_PASS=p DS_VAULT=/vault/Music DS_OTP=123456 \
  flutter test test/ds_integration_test.dart
# File Station（同じテストサーバー。DS_MUSIC は曲のある共有フォルダ、既定 /music）
DS_URL=127.0.0.1:5000 DS_USER=u DS_PASS=p flutter test test/fs_integration_test.dart
```

`fake_dsm.py` は応答の形を DSM に合わせたものなので、実機の Audio Station と細部が違う可能性があります。
