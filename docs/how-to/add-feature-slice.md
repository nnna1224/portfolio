# ページと機能スライスを追加する

構成の理由は [ADR-0002](../adr/0002-modular-monolith-vertical-slice.adoc)。

## ページ（Hugo のセクション）
1. 原稿を `content/<section>/` に置き、一覧のページは `content/<section>/_index.md` にする。
2. テンプレートを `layouts/<section>/`（一覧は `section.html`、各ページは `page.html`）に置く。共通の部品は `layouts/_partials/` に置く。
3. 原稿に必須の項目は、テンプレートの先頭で確かめ、足りなければ `{{ errorf "…" }}` でビルドを止める。
4. 写真は原稿と同じディレクトリ（Page Bundle）に置き、Hugo の画像処理（`.Resize`、`.Process`、`.Exif`、`.Colors`）で扱う。

## 状態を持つ部分（Elm）
1. 純粋な処理を `elm/src/Features/<Slice>/` に書く。公開 API は `elm/src/Features/<Slice>.elm` に置き、必要な関数だけ `exposing` する。
2. テストを `elm/tests/` に書く。
3. ページに埋め込むプログラムを `elm/src/Islands/<Name>.elm` に置く。`main` は `Browser.element` にし、使うのはスライスの公開 API だけにする。スライス同士は import せず、別のスライスの値はアイランドが受け取って渡す。
4. テンプレートに `<div data-elm-island="Islands.<Name>" data-flags='{{ $flags | jsonify }}'></div>` を書く。ビルド時に分かる値（写真の寸法、EXIF、主な色など）は flags で渡す。
5. `dev` で確かめる。Elm の変更は自動でコンパイルされ、ページが再読み込みされる。

## 共通
1. 要件 ID を `docs/spec/<slice>.adoc` に書き、テスト名に `[ID]` を付けてトレーサビリティ表に載せる。
2. 設計判断があれば `docs/adr/NNNN-*.adoc` を追加し、[docs/README.md](../README.md) の一覧と C4 の Level 3 を更新する。
3. `check` を実行する。境界の違反は `[SB-04]` のテストが `( importer, target )` の形で示す。
