# ビルドした public/ を確かめる（docs/spec/foundation.adoc）
cd "$(git rev-parse --show-toplevel)/public"

echo "[FNT-04] CSS が参照するフォントと、そのライセンス文書が配信される"
css=$(find css -name 'site*.css' | head -n 1)
test -n "$css"
font=$(grep -oE 'url\(["]?[^")]*NotoSansJP-Regular\.otf["]?\)' "$css" | sed -E 's/url\(["]?([^")]*)["]?\)/\1/')
test -n "$font"
test -f "css/$font"
test -f vendor/noto-sans-jp/OFL.txt

echo "[VND-03] Open Props のライセンス文書が配信される"
test -f vendor/open-props/LICENSE
