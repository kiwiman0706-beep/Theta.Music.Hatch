# 確かめたこと・まだのこと

## 確かめたこと（この環境で）

- `flutter analyze`・`flutter test`（検索・音声コマンドの解釈・お気に入り・棚の中身・Obsidian のマージ）
- WebDAV（wsgidav）での結合テスト：スキャン・タグ（MP3/FLAC/M4A/Shift_JIS）・Theta Vault への書き出し（`.base`・`.theta/vault.json`・`id`）・Vault からのお気に入りの復元
- DSM の真似（`test/fake_dsm.py`）での結合テスト：ログイン（2 段階認証→デバイストークン）・全曲の取得・ストリーム・カバー・★評価の往復・File Station での書き出し
- 本番の鍵（仮の鍵で代用）で APK を作ると、権限 `app.thetahatch.permission.SHARE` の定義が入り、デバッグ鍵では入らないこと
- 画面（Web で描いたスクリーンショット）：iPod・Theta の各画面
- Linux 版（Ubuntu 24.04・Xvfb・PulseAudio）：起動、AURUM の見た目、キーボード操作、WebDAV（wsgidav）でのスキャンと再生（libmpv）、MPRIS の PlaybackStatus、D-Bus・鍵束が無くても起動して再生できること
- Linux 版 1.10.1：`hatch.json` の `ui.skin` で起動時のスキン・書き換え（置き換えで書いても）に追従、幅 640 の窓に収まる、Android 用のチャンネルを呼ばない（MissingPluginException がログに出ない）

## 実機で未確認

- Linux 版：実際のデスクトップ（GNOME・KDE・Hyprland）での MPRIS の操作・鍵束への保存・音の出力・窓のアイコン。Hyprland で GTK の帯が消えて hyprbars だけになるか、ドックがアイコンと窓を結び付けるか（app_id）。Theta OS での「更新」の文言
- AURUM（紺のベルベットと金の縁、金の円盤のホイール）：Linux 版で見た目と、回すと刻みが回ることを確かめた。Android 実機（指でなぞったときの滑らかさ）は未確認

- 再生・バックグラウンド再生・ロック画面の操作・通知のジャケット（audio_service に作り直した。1.2.0）
- Android Auto：一覧（お気に入り・最近再生・アーティスト・アルバム）・音声の「〇〇を再生」・ジャケット（提供元不明のアプリを許可して確かめる）
- オーディオビジュアライザー（Android の Visualizer。マイクの許可・実際の音に合わせた動き。Web 版では仮のデータで見た目だけ確かめた）
- 本物の Synology（Audio Station・File Station）での動作。fake_dsm と細部が違うかもしれない
- 音声検索（Android の音声入力画面）
- クリック音（SoundPool。メディア音量で鳴るか）
- ハブ（Theta Home Hatch）から：スキン・NAS の設定・パスワード・デバイストークンの受け取り（デバイストークンを別アプリで使い回せるかは Synology 次第）
- 「更新する」でハブの更新画面が開く／ハブが無ければ Releases が開く
- Fold の広げた画面で横並びになる・モードの一覧で MENU を押すと左のタブが文字付きに広がる
- 実際の NAS で棚（`▶`）：棚の外・`_` のフォルダ・`▶ミュージックビデオ` の動画が曲に入らない（WebDAV は wsgidav で確認済み。DS audio の Audio Station のパスでは未確認）
- File Station（接続方式）：本物の DSM 7 で、一覧・タグ・ジャケット・再生、**シーク（`SYNO.FileStation.Download` の `mode=open` が Range に応えるか）**、セッション `FileStation` でのログイン・2 段階認証（テスト用 DSM では確認済み）
- 整理の記録：実際の NAS で曲を動かして記録を書き、スキャンで曲のお気に入りが付け替わる（WebDAV・テスト用 DSM では確認済み。実機の File Station の List と、Audio Station のパスの形は未確認）
- Theta Home の棚：お気に入り・最近再生のジャケットが並び、押すと再生する
- パスワード・デバイストークンの暗号化保存（前の版の平文からの移し替え）
- 11 種のスキンの見た目（Flutter の Web 版で 11 種とも描いて確かめた。実機は未確認）
- Theta スキンの新しい配置（左にタブ付きのリスト、再生中の曲、クリックホイール）：Web 版で縦 412×915・横 1280×800・915×412 を確かめた。実機の回転・ホイールの操作感は未確認
- 再生中の曲の表示（曲順を入れ替えたとき・アルバムの途中から再生したとき）：直したが実機では未確認
- ホイールの案内（MENU・中央・リングの文字が状況で変わる）：Web 版で見た目を確かめた
- Theta のホイールのフォーカス（再生中：音量・シーク／リスト：選ぶ）、ジャケットの背景、サムネイル：Web 版で見た目だけ確かめた。続けて曲を選んだときに違う曲が流れないか（1.3.0 で直した）は実機で
