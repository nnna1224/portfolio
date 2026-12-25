# Portfolio (Nagito Hara)

原凪利のポートフォリオサイト。雑誌でよく使われるレイアウトで、作品は写真を中心に、それ以外は文字を中心に見せる。

## 技術
- ページの生成と画像処理：Hugo
- 状態を持つ部分：Elm（ページに埋め込むアイランド）
- 見た目と動き：CSS（Open Props などの CSS ライブラリを無改変で同梱）

Node.js と npm は使わない。選んだ理由は [ADR-0001](docs/adr/0001-adopt-hugo-and-elm.adoc)。

## 開発環境
**Nix（flakes 有効）**を使う（WSL2（Ubuntu など）または Linux / macOS）。ツールとコマンドはすべて `flake.nix` で管理する（[ADR-0003](docs/adr/0003-nix-toolchain.adoc)）。

### 事前に必要なもの
- Nix（flakes を有効化）
- （任意）direnv と nix-direnv：ディレクトリに入るだけで `nix develop` の環境になる

## コマンド
| 処理 | nix shell に入らない場合 | `nix develop` / direnv |
|---|---|---|
| 開発サーバー（http://localhost:1313・自動リロード） | `nix run` | `dev` |
| 本番ビルド（`public/`） | `nix run .#build` | `build` |
| Elm のテスト（Deno で実行） | `nix run .#tests` | `tests` |
| 整形と lint の自動修正 | `nix run .#fmt` | `fmt` |
| 第三者の配布物・整形・lint・テスト・ビルドの一括確認 | `nix run .#check` | `check` |
| コマンド一覧 | — | `help` |

テストのコマンドが `test` ではなく `tests` なのは、bash の組み込みコマンド `test` が優先されて呼べないため。

ドキュメントは [docs/README.md](docs/README.md)。

## サードパーティの配布物
`vendor/` に無改変で置き、ライセンス文書と一緒に `/vendor/<name>/` から配信する。無改変であることは `check` が `vendor/SHA256SUMS` で確かめる（[ADR-0004](docs/adr/0004-vendor-third-party-assets.adoc)）。

| 名前 | 版 | ライセンス | 著作権表示 | 場所 |
|---|---|---|---|---|
| Noto Sans JP Regular（`NotoSansJP-Regular.otf`） | notofonts/noto-cjk の SubsetOTF | SIL Open Font License 1.1 | Copyright 2014-2021 Adobe (http://www.adobe.com/), with Reserved Font Name 'Source' | [vendor/noto-sans-jp/](vendor/noto-sans-jp/)（全文は [OFL.txt](vendor/noto-sans-jp/OFL.txt)） |
| Noto Serif JP Regular（`NotoSerifJP-Regular.otf`。題・見出し・身分証カードに使う） | notofonts/noto-cjk の SubsetOTF（2.003） | SIL Open Font License 1.1 | © 2017-2024 Adobe (http://www.adobe.com/)（フォントに埋め込まれた表示。同梱の OFL.txt は google/fonts のもの） | [vendor/noto-serif-jp/](vendor/noto-serif-jp/)（全文は [OFL.txt](vendor/noto-serif-jp/OFL.txt)） |
| Open Props（`open-props.min.css`） | 1.7.23 | MIT | Copyright (c) 2021 Adam Argyle | [vendor/open-props/](vendor/open-props/)（全文は [LICENSE](vendor/open-props/LICENSE)） |
| Phosphor Icons（Light の SVG のうち使うものだけ。ADR-0014） | 2.1.1 | MIT | Copyright (c) 2023 Phosphor Icons | [vendor/phosphor-icons/](vendor/phosphor-icons/)（全文は [LICENSE](vendor/phosphor-icons/LICENSE)） |

- フォント単体は販売しない。フォントを差し替える・改変する（サブセット化や WOFF2 への変換を含む）前に [ADR-0005](docs/adr/0005-self-hosted-noto-sans-jp.adoc)（Noto Serif JP は [ADR-0009](docs/adr/0009-self-hosted-noto-serif-jp.adoc) も）を読む。手順は [docs/how-to/replace-font.md](docs/how-to/replace-font.md)。
- ライブラリを足す手順は [docs/how-to/add-vendored-library.md](docs/how-to/add-vendored-library.md)。
