# ドキュメント索引（Diátaxis）

静的な仕様と設計判断は AsciiDoc、手順は Markdown（Docs as Code）。

| 区分 | 目的 | 文書 |
|---|---|---|
| Tutorials | 学ぶ | （予定）初回セットアップ |
| How-to | 達成する | [how-to/add-feature-slice.md](how-to/add-feature-slice.md), [how-to/add-vendored-library.md](how-to/add-vendored-library.md), [how-to/replace-font.md](how-to/replace-font.md)、コマンド一覧は [README](../README.md#コマンド) |
| Reference | 調べる | [spec/foundation.adoc](spec/foundation.adoc), [spec/site.adoc](spec/site.adoc), [spec/top.adoc](spec/top.adoc), [spec/about.adoc](spec/about.adoc), [spec/works.adoc](spec/works.adoc), [spec/schedule.adoc](spec/schedule.adoc), [architecture/c4.adoc](architecture/c4.adoc)、第三者の配布物は [README](../README.md#サードパーティの配布物) |
| Explanation | 理解する | [adr/](adr/) |

## ADR 一覧
- [0001 Hugo + Elm を採用し、Node.js と npm を使わない](adr/0001-adopt-hugo-and-elm.adoc)
- [0002 Modular Monolith + Vertical Slice、Elm のアイランド、Functional Core / Imperative Shell](adr/0002-modular-monolith-vertical-slice.adoc)
- [0003 ツールとコマンドを Nix flake で管理する](adr/0003-nix-toolchain.adoc)
- [0004 第三者の配布物を vendor/ に無改変で同梱する](adr/0004-vendor-third-party-assets.adoc)（取り込む対象に SVG のアイコンを ADR-0014 で追加）
- [0005 Noto Sans JP を無改変で自己ホストする](adr/0005-self-hosted-noto-sans-jp.adoc)
- [0006 演出は CSS を第一にし、アート系の動きを積極的に採用する](adr/0006-css-first-motion.adoc)
- [0007 ノート風はノートの欄だけに静的に使い、data: の SVG ノイズを許す](adr/0007-notebook-style-for-notes.adoc)（ADR-0012 で置き換え）
- [0008 閲覧時の外部通信の基準](adr/0008-external-requests-at-view-time.adoc)
- [0009 明朝の書体 Noto Serif JP を無改変で自己ホストする](adr/0009-self-hosted-noto-serif-jp.adoc)
- [0010 身分証カードの傾きを Elm のアイランドで書き、端末の傾きは起動用の JS がポートに渡す](adr/0010-parallax-island-and-device-orientation.adoc)
- [0011 サイト内の設定（動きの入・切）を Elm のアイランドで持ち、OS の設定には連動しない](adr/0011-site-settings-island.adoc)
- [0012 Notes の欄をなくし、ナビゲーションに Schedule を入れる](adr/0012-drop-notes-section.adoc)
- [0013 身分証カードの拡大はチェックボックスと CSS で、タップとフリックの判定は Elm のアイランドで行う](adr/0013-card-zoom-and-flick.adoc)
- [0014 アイコンは Phosphor Icons の SVG を vendor/ に無改変で置き、CSS の mask で使う](adr/0014-vendored-svg-icons.adoc)
