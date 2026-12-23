# 本文のフォントを差し替える・更新する

フォントの扱いの判断は [ADR-0005](../adr/0005-self-hosted-noto-sans-jp.adoc)（Top の身分証カードの Noto Serif JP は [ADR-0009](../adr/0009-self-hosted-noto-serif-jp-for-idcard.adoc)。手順は同じで、パスと google/fonts の `ofl/notoserifjp/OFL.txt` を読み替える）、利用者向けのライセンス表記は [README](../../README.md#サードパーティの配布物)。

## 同じフォントの新しい版に更新する（無改変）
1. 取得元（ADR-0005 の Context）から OTF を変換せずに取得し、`vendor/noto-sans-jp/NotoSansJP-Regular.otf` へ上書きする。
2. 著作権表示を含む `OFL.txt`（google/fonts の `ofl/notosansjp/OFL.txt`）で同じディレクトリの `OFL.txt` を上書きする。著作権表示が変わっていれば、README の表と `scripts/check-vendor.sh`（FNT-02）も直す。
3. `vendor/SHA256SUMS` のフォントの行と、`docs/spec/foundation.adoc` の FNT-01 を、新しい `sha256sum` の値に書き換える。
4. `check` を実行する。`dev` で開き、本文が新しいフォントで表示されることを確かめる。

## 別のフォントに替える・ファイルを改変する
何が改変に当たるかは ADR-0005 の Decision 1。作業の前に ADR-0005 を改める（新しい ADR で置き換え、ADR-0005 の Status を更新する）。

1. 新しいフォントのライセンスを読み、配布の条件（同梱するファイル・予約フォント名・改変の可否）を ADR に書く。
2. フォントとライセンス文書を `vendor/<name>/` に置き、`vendor/SHA256SUMS` を更新する。
3. `assets/css/main.css` の `@font-face` と `font-family` を直す。URL は `../vendor/<name>/…` の形にする（FNT-03）。
4. `scripts/check-vendor.sh`・`scripts/check-site.sh`、`docs/spec/foundation.adoc` の FNT-01〜04、README の表、C4 の Level 2 を直す。
5. 不要になったフォントのディレクトリを削除し、`check` を実行する。
