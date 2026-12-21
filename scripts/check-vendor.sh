# 第三者の配布物とライセンス、フォントの参照を確かめる（docs/spec/foundation.adoc）
cd "$(git rev-parse --show-toplevel)"

echo "[VND-01][FNT-01] vendor/ の配布物は無改変（sha256 が vendor/SHA256SUMS に一致する）"
(cd vendor && sha256sum --check --strict --quiet SHA256SUMS)

echo "[FNT-02] フォントと同じディレクトリに、著作権表示を含む OFL.txt がある"
grep -q "Copyright 2014-2021 Adobe" vendor/noto-sans-jp/OFL.txt
grep -q "SIL OPEN FONT LICENSE Version 1.1" vendor/noto-sans-jp/OFL.txt

echo "[VND-02] Open Props と同じディレクトリに、著作権表示を含む MIT ライセンスがある"
grep -q "MIT License" vendor/open-props/LICENSE
grep -q "Copyright (c) 2021 Adam Argyle" vendor/open-props/LICENSE

echo "[FNT-03] CSS の url() は自サイトのフォントだけを参照する"
urls=$(grep -ohE 'url\([^)]*\)' assets/css/*.css)
if [ "$urls" != 'url("../vendor/noto-sans-jp/NotoSansJP-Regular.otf")' ]; then
  echo "想定外の url()：" >&2
  echo "$urls" >&2
  exit 1
fi
