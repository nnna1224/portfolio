# 第三者の配布物とライセンス、フォントの参照を確かめる（docs/spec/foundation.adoc）
cd "$(git rev-parse --show-toplevel)"

echo "[VND-01][FNT-01] vendor/ の配布物は無改変（sha256 が vendor/SHA256SUMS に一致する）"
(cd vendor && sha256sum --check --strict --quiet SHA256SUMS)

echo "[FNT-02] フォントと同じディレクトリに、著作権表示を含む OFL.txt がある"
grep -q "Copyright 2014-2021 Adobe" vendor/noto-sans-jp/OFL.txt
grep -q "SIL OPEN FONT LICENSE Version 1.1" vendor/noto-sans-jp/OFL.txt
grep -q "Copyright 2012 Google Inc." vendor/noto-serif-jp/OFL.txt
grep -q "SIL OPEN FONT LICENSE Version 1.1" vendor/noto-serif-jp/OFL.txt

echo "[VND-02] Open Props と同じディレクトリに、著作権表示を含む MIT ライセンスがある"
grep -q "MIT License" vendor/open-props/LICENSE
grep -q "Copyright (c) 2021 Adam Argyle" vendor/open-props/LICENSE

echo "[VND-04] Phosphor Icons と同じディレクトリに、著作権表示を含む MIT ライセンスがある"
grep -q "MIT License" vendor/phosphor-icons/LICENSE
grep -q "Copyright (c) 2023 Phosphor Icons" vendor/phosphor-icons/LICENSE

echo "[VND-06] Phosphor Icons の SVG はスクリプトを含まない"
if grep -liE "<script|\bon[a-z]+=" vendor/phosphor-icons/*.svg; then
  echo "スクリプトを含む SVG がある（上のファイル）" >&2
  exit 1
fi

echo "[FNT-03] CSS の url() は自サイトの相対パスと data: だけで、外部の URL を参照しない"
# url() を 1 つずつ取り出す。引用符の対で取り出すので、data: の SVG の中の url(%23f) で切れない
css_urls() {
  grep -ohE "url\(\"[^\"]*\"\)|url\('[^']*'\)|url\([^\"')][^)]*\)" "$@" |
    sed -E "s/^url\(['\"]?//; s/['\"]?\)$//"
}
# 許さない URL を出力する：スキーム（http: など）つき、// で始まる、/ で始まる（自サイトの相対パスでない）
disallowed() {
  grep -vE '^data:' | grep -E '^([A-Za-z][A-Za-z0-9+.-]*:|/)' || true
}
example() {
  local css=$1 want=$2 got
  got=$(printf "%s\n" "$css" | css_urls | disallowed)
  if [ "$got" != "$want" ]; then
    echo "例が合わない：$css → 「$got」（期待：「$want」）" >&2
    exit 1
  fi
}
example 'a { src: url("../vendor/noto-sans-jp/NotoSansJP-Regular.otf"); }' ''
example "a { background: url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg'%3E%3Crect filter='url(%23f)'/%3E%3C/svg%3E\"); }" ''
example 'a { background: url("https://example.com/a.png"), url(x.png); }' 'https://example.com/a.png'
example "a { background: url('//cdn.example.com/a.png'); }" '//cdn.example.com/a.png'
example 'a { background: url(/a.png); }' '/a.png'
example "a { background: url(\"data:image/svg+xml,%3Csvg%3E%3Crect filter='url(%23f)'/%3E%3C/svg%3E\"), url(http://x.test/b); }" 'http://x.test/b'

bad=$(css_urls assets/css/*.css | disallowed)
if [ -n "$bad" ]; then
  echo "外部の URL を参照している：" >&2
  echo "$bad" >&2
  exit 1
fi
grep -qF 'url("../vendor/noto-sans-jp/NotoSansJP-Regular.otf")' assets/css/main.css
grep -qF 'url("../vendor/noto-serif-jp/NotoSerifJP-Regular.otf")' assets/css/main.css
