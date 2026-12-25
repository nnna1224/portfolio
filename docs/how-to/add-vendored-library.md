# 第三者の CSS ライブラリ・アイコンを追加する・更新する

判断は [ADR-0004](../adr/0004-vendor-third-party-assets.adoc)（アイコンの SVG は [ADR-0014](../adr/0014-vendored-svg-icons.adoc)）。第三者の JS は、この手順で入れる前に ADR で判断する。

## 追加する
1. ライセンスを読み、配布の条件（著作権表示とライセンス文の同梱、改変の可否）を確かめる。
2. 配布物を取得したそのままの形で `vendor/<name>/` に置き、同じ版のライセンス文書も同じディレクトリに置く。取得元の URL と版は ADR か README に記録する。
   ```sh
   curl -fL -o vendor/<name>/<file>.css https://unpkg.com/<package>@<version>/<file>.css
   curl -fL -o vendor/<name>/LICENSE https://unpkg.com/<package>@<version>/LICENSE
   ```
3. `vendor/SHA256SUMS` に行を足す。
   ```sh
   (cd vendor && sha256sum <name>/<file>.css >> SHA256SUMS)
   ```
4. `layouts/_partials/head.html` の `slice` に `(resources.Get "vendor/<name>/<file>.css")` を足す。順番は、ライブラリを先に、サイトの `css/main.css` を最後にする。
5. `scripts/check-vendor.sh` と `scripts/check-site.sh` にライセンスの確認を足し、`docs/spec/foundation.adoc` に要件 ID とトレーサビリティを追加する。
6. README の「サードパーティの配布物」の表に行を足す。
7. `check` を実行する。

## Phosphor Icons のアイコンを足す
1. [Phosphor Icons](https://phosphoricons.com/) で名前を探し、Light の SVG を取得する。版は README の表と同じにする。
   ```sh
   curl -fL -o vendor/phosphor-icons/<name>-light.svg https://unpkg.com/@phosphor-icons/core@2.1.1/assets/light/<name>-light.svg
   ```
2. `vendor/SHA256SUMS` に行を足す（上の手順 3 と同じ）。
3. CSS の疑似要素で `--icon: url("../vendor/phosphor-icons/<name>-light.svg");` を指定し、`main.css` のアイコンの共通の規則（`mask` で地を文字の色で塗る）のセレクタにその疑似要素を足す。
4. `check` を実行する。

## 更新する
1. 新しい版の配布物とライセンス文書で上書きする。
2. `vendor/SHA256SUMS` の該当する行を、新しい `sha256sum` の値に書き換える。
3. README の表の版と、変わっていれば著作権表示を直す。
4. `check` を実行し、`dev` で見た目と動きを確かめる。
