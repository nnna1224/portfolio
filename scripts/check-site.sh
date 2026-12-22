# ビルドした public/ と CSS を確かめる（docs/spec/foundation.adoc、docs/spec/notes.adoc）
root=$(git rev-parse --show-toplevel)
cd "$root/public"

echo "[FNT-04] CSS が参照するフォントと、そのライセンス文書が配信される"
css=$(find css -name 'site*.css' | head -n 1)
test -n "$css"
font=$(grep -oE 'url\(["]?[^")]*NotoSansJP-Regular\.otf["]?\)' "$css" | sed -E 's/url\(["]?([^")]*)["]?\)/\1/')
test -n "$font"
test -f "css/$font"
test -f vendor/noto-sans-jp/OFL.txt

echo "[VND-03] Open Props のライセンス文書が配信される"
test -f vendor/open-props/LICENSE

# --- ノートの欄 ---
# 検査用のノートは testdata/ に置き、本番の content/ には入れない。
# content/notes/_index.md に検査用のノートを足した一時的なサイトをビルドして確かめる
cd "$root"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# notes_site <名前> <ノート…>：ノートの欄だけのサイトを $tmp/<名前> にビルドする（失敗したら非 0）
notes_site() {
  local out=$tmp/$1
  shift
  mkdir -p "$out/content/notes"
  cp content/notes/_index.md "$out/content/notes/"
  [ $# -eq 0 ] || cp -r "$@" "$out/content/notes/"
  hugo build --minify --panicOnWarning \
    --contentDir "$out/content" --destination "$out/public" > /dev/null 2> "$out/stderr"
}

# fails_with <名前> <ノート> <画像> <メッセージに含む語>：ビルドが失敗し、render hook の errorf が
# 「画像（ノートのパス）」の形で画像とノートを示す（Hugo 自身のエラーで落ちたのでないことを確かめる）
fails_with() {
  if notes_site "$1" "$2"; then
    echo "ビルドが失敗するはずのノートでビルドが通った：$2" >&2
    exit 1
  fi
  local note
  note=notes/$(basename "$2")
  [ -f "$2" ] || note=$note/index.md
  grep -qF "$3（$note）" "$tmp/$1/stderr"
  grep -qF "$4" "$tmp/$1/stderr"
}

# CSS をコメントなし・空白を詰めた 1 行にする（"a { b: c; }" → "a{b:c;}"、"0.13" → ".13"）
squash() {
  sed -zE 's#/\*([^*]|\*+[^*/])*\*+/##g' "$1" | tr -s ' \n\t' ' ' |
    sed -E 's/^ //; s/ ?([{};,>]) ?/\1/g; s/\( /(/g; s/ \)/)/g; s/: /:/g; s/([^0-9])0\./\1./g'
}
nb_css=assets/css/notebook.css
nb=$(squash "$nb_css")
# rule <セレクタの正規表現> <宣言の正規表現>：そのセレクタの規則に宣言がある
rule() {
  grep -qE "(^|[}])[^{}]*$1[^{}]*\{[^}]*$2" <<< "$nb"
}
# not <コマンド…>：コマンドが失敗することを確かめる（"! コマンド" は set -e で止まらないため）
not() {
  ! "$@"
}

notes_site samples testdata/notes/*
notes_site empty
s=$tmp/samples/public
q='["]?' # minify は属性の引用符を省く

echo "[NB-01] content/notes/_index.md から一覧ページ /notes/index.html が出力される"
test -f public/notes/index.html

echo "[NB-02] 一覧は日付の新しい順に日付と題名のリンクを並べ、長い題名を 1 行に収め、0 件なら文言を出す"
order=$(grep -oE "href=$q/notes/[a-z-]+/" "$s/notes/index.html" | sed -E 's#.*/notes/##; s#/$##' | tr '\n' ' ')
test "$order" = "snow winter-solstice long-title "
grep -qE "<time datetime=${q}2026-12-21${q}>2026-12-21</time>" "$s/notes/index.html"
grep -qF "まだノートはありません" "$tmp/empty/public/notes/index.html"
not grep -qF "まだノートはありません" "$s/notes/index.html"
rule '\.notebook-list li' 'white-space:nowrap'
rule '\.notebook-list li' 'overflow:hidden'
rule '\.notebook-list li' 'text-overflow:ellipsis'

echo "[NB-03] ノートのページに題名・日付・本文・一覧へ戻るリンクがある"
page=$s/notes/snow/index.html
grep -qF "<h1>雪（見本）</h1>" "$page"
grep -qE "<time datetime=${q}2026-12-21${q}>" "$page"
grep -qF "これは検査用の見本のノートです" "$page"
grep -qE "href=$q/notes/$q>" "$page"

echo "[NB-04] 欄のページの main だけが notebook クラスを持ち、notebook.css は .notebook の下に限られ、結合に入る"
for f in "$s/notes/index.html" "$page" "$tmp/empty/public/notes/index.html"; do
  grep -qE "<main class=${q}notebook${q}>" "$f"
done
not grep -qF "notebook" public/index.html
selectors=$(grep -oE '(^|[}])[^{}]+\{' <<< "$nb" | sed -E 's/^[}]//; s/\{$//; :a; s/\([^()]*\)//g; ta' | tr ',' '\n')
if grep -vE '^\.notebook([ .:>[]|$)' <<< "$selectors"; then
  echo "↑ .notebook で始まらないセレクタ" >&2
  exit 1
fi
grep -qF '(resources.Get "css/notebook.css")' layouts/_partials/head.html
grep -qF '.notebook' "$(find public/css -name 'site*.css' | head -n 1)"
# ノート以外のページでは、画像と表が Hugo の既定の出力になる（render hook はノートの欄だけに効く）。
# 検査用のテーマ（testdata/themes/plain-page）が、本文をそのまま出すページのテンプレートを足す
other=$tmp/other
mkdir -p "$other/content"
cp -r testdata/plain-page "$other/content/"
hugo build --minify --panicOnWarning --themesDir testdata/themes --theme plain-page \
  --contentDir "$other/content" --destination "$other/public" > /dev/null
plain=$other/public/plain-page/index.html
grep -qE "<img src=${q}https://example.com/a.png${q} alt=" "$plain"
grep -qE "<img src=${q}sample.png${q} alt=" "$plain"
grep -qF '<table><thead>' "$plain"
not grep -qE 'notebook|<figure|--nb-' "$plain"

echo "[NB-05] 和紙：地色、画面に固定した 2 つの光、data: の SVG のノイズ、画面の高さを覆う"
grep -qiF 'background-color:#f7f5ee' <<< "$nb"
grep -qF 'radial-gradient(ellipse at 30% 25%,rgba(255,253,246,.6),transparent 60%)' <<< "$nb"
grep -qF 'radial-gradient(ellipse at 80% 85%,var(--nb-kinari),transparent 55%)' <<< "$nb"
rule '\.notebook' '--nb-kinari:rgba\(205,194,167,\.14\)'
test "$(grep -oF "url(\"data:image/svg+xml,%3Csvg" <<< "$nb" | wc -l)" -eq 2
test "$(grep -oF "%3CfeTurbulence type='fractalNoise'" <<< "$nb" | wc -l)" -eq 2
grep -qF "baseFrequency='.012 .2' numOctaves='3' seed='3'" "$nb_css"
grep -qF "baseFrequency='.85' numOctaves='2'" "$nb_css"
rule '\.notebook' 'background-attachment:scroll,scroll,scroll,scroll,fixed,fixed'
rule '\.notebook' 'min-height:100dvh'

echo "[NB-06] 横罫線：1px、rgba(60,52,36,.13)、間隔 g = 34px、縦線なし"
rule '\.notebook' '--nb-gap:34px'
rule '\.notebook' '--nb-ink-rule:rgba\(60,52,36,\.13\)'
grep -qF 'linear-gradient(transparent var(--nb-rule),var(--nb-ink-rule) var(--nb-rule) calc(var(--nb-rule) + 1px),transparent calc(var(--nb-rule) + 1px))' <<< "$nb"
rule '\.notebook' 'background-size:var\(--nb-dot-pitch\) var\(--nb-gap\),100% var\(--nb-gap\),'
# 縦線になる層（横向きの linear-gradient）がない
not grep -qE 'linear-gradient\((to (left|right)|-?(90|270)deg)' <<< "$nb"

echo "[NB-07] ドット：罫線の上に 2g = 68px 間隔、半径 1.3px、rgba(60,52,36,.3)、紙の横の中心に 1 つ"
rule '\.notebook' '--nb-dot-pitch:68px'
rule '\.notebook' '--nb-ink-dot:rgba\(60,52,36,\.3\)'
grep -qF 'radial-gradient(circle 1.3px at 50% calc(var(--nb-rule) + .5px),var(--nb-ink-dot)' <<< "$nb"
rule '\.notebook' 'background-position:50% 0,'

echo "[NB-08] 本文の文字は 20px（= round(0.6 × 34)）、line-height は g、色 #1F1F1F"
rule '\.notebook' '--nb-font:20px'
rule '\.notebook' 'font-size:var\(--nb-font\)'
rule '\.notebook' 'line-height:var\(--nb-gap\)'
rule '\.notebook' 'color:#1f1f1f'

echo "[NB-09] 罫線は行ボックスの上端から 28px（= round(34/2 + 0.556 × 20)）、周期の原点は本文の 1 行目"
rule '\.notebook' '--nb-rule:28px'
rule '\.notebook' 'padding-block:calc\(2 \* var\(--nb-gap\)\)'

echo "[NB-10] 本文のブロックの行の高さと上下の余白は g の整数倍、インラインの要素は行ボックスを広げない"
vertical='line-height|margin|margin-(top|bottom|block|block-start|block-end)|padding|padding-(top|bottom|block|block-start|block-end)|border|border-width|border-(top|bottom|block|block-start|block-end)(-width)?'
decls=$(grep -oE "(^|[{;])($vertical):[^;}]*" <<< "$nb" | sed -E 's/^[{;]//')
offgrid=$(sed -E 's/^line-height:1$//; s/^[^:]+://; s/calc\([0-9]+ \* var\(--nb-gap\)\)|var\(--nb-gap\)|\b0\b|auto//g; s/ //g' <<< "$decls" | grep -v '^$' || true)
if [ -n "$offgrid" ]; then
  echo "g の整数倍でない値：" >&2
  echo "$decls" >&2
  exit 1
fi
# ブロックの高さを固定する宣言は、紙の min-height（NB-05）と画像の枠（NB-14・NB-15）だけ
heights=$(grep -oE '(^|[}])[^{}]*\{[^}]*' <<< "$nb" | sed -E 's/^[}]//' | grep -E '[{;](min-|max-)?(height|block-size):' |
  grep -vE '^\.notebook( figure img)?\{' || true)
if [ -n "$heights" ]; then
  echo "高さを固定する想定外の規則：" >&2
  echo "$heights" >&2
  exit 1
fi
rule '\.notebook :is\(a,code,sup,sub' 'line-height:1;vertical-align:baseline'
rule '\.notebook sup' 'position:relative;inset-block-start:'
rule '\.notebook sub' 'position:relative;inset-block-start:'
rule '\.notebook pre' 'white-space:pre-wrap'
rule '\.notebook h1' 'line-height:calc\(2 \* var\(--nb-gap\)\)'

echo "[NB-11] 寸法は .notebook の変数として 1 か所に書き、hugo.toml の params.notebook.gap と一致する"
literals=$(grep -nE '(^|[^0-9.])(34|68|20|28)px' <(sed -zE 's#/\*([^*]|\*+[^*/])*\*+/##g' "$nb_css") |
  grep -vE '^[0-9]+: *--nb-(gap|dot-pitch|font|rule): *(34|68|20|28)px; *$' || true)
if [ -n "$literals" ]; then
  echo "変数の宣言の外にある寸法：" >&2
  echo "$literals" >&2
  exit 1
fi
not grep -qE -- '--nb-[a-z-]+:[^;]*round\(' <<< "$nb"
gap=$(sed -nE '/^\[params\.notebook\]/,/^\[/ s/^ *gap *= *([0-9]+) *$/\1/p' hugo.toml)
test "$gap" = 34
rule '\.notebook' "--nb-gap:${gap}px"
rule '\.notebook' "--nb-dot-pitch:$((2 * gap))px"

echo "[NB-12] この欄に演出はない（animation・transition・@keyframes・アイランドがない）"
not grep -qE 'animation|transition|@keyframes' "$nb_css"
not grep -qF 'data-elm-island' "$s/notes/index.html" "$page"

echo "[NB-14] 画像は <figure> の <img> になり、元の大きさを style に書き、枠の高さを表示時に g の倍数に丸める"
img=$(grep -oE '<figure><img [^>]*>' "$page")
grep -qF -- '--nb-w:1200px' <<< "$img"
grep -qF -- '--nb-ratio:800/1200' <<< "$img"
rule '\.notebook figure' 'container-type:inline-size'
rule '\.notebook figure img' 'display:block'
rule '\.notebook figure img' 'width:min\(100%,var\(--nb-w\)\)'
rule '\.notebook figure img' 'height:max\(var\(--nb-gap\),round\(nearest,calc\(min\(100cqi,var\(--nb-w\)\) \* var\(--nb-ratio\)\),var\(--nb-gap\)\)\)'
rule '\.notebook figure img' 'object-fit:cover'

echo "[NB-15] 画像の代わりの高さ：--nb-rows = max(1, round(H / g)) を round() の高さより先に宣言する"
grep -qF -- '--nb-rows:24' <<< "$img" # round(800 / 34) = 24
rule '\.notebook figure img' 'height:calc\(var\(--nb-rows\) \* var\(--nb-gap\)\);height:max\('

echo "[NB-16] キャプションは <figcaption>（line-height は g）、<figure> の上下は g、大きさの取れない画像はビルドを止める"
grep -qE '<figcaption>見本の画像のキャプション（仮の文）</figcaption></figure>' "$page"
rule '\.notebook figure' 'margin-block:var\(--nb-gap\)'
rule '\.notebook figcaption' 'line-height:var\(--nb-gap\)'
fails_with external testdata/broken/external-image.md 'https://example.com/a.png' 'ページのリソース'
fails_with svg testdata/broken/svg-image a.svg 'SVG でない'

echo "[NB-17] 表は .notebook-table に包まれ、各行の高さは g"
grep -qE "<div class=${q}notebook-table${q}[ >]" "$page"
rule '\.notebook table' 'border-collapse:collapse'
rule '\.notebook table' 'border-spacing:0'
rule '\.notebook :is\(th,td\)' 'padding-block:0'
rule '\.notebook :is\(th,td\)' 'line-height:var\(--nb-gap\)'
rule '\.notebook :is\(th,td\)' 'white-space:nowrap'

echo "[NB-18] 表は自分の横線を引かず、列の間に罫線の色の縦線、見出しの行にうすい生成り"
not rule '\.notebook[^{]*(table|th|td|tr|thead|tbody)' 'border(-top|-bottom|-block[a-z-]*)?:'
rule '\.notebook :is\(th,td\)' 'border-inline:1px solid var\(--nb-ink-rule\)'
rule '\.notebook th' 'background-color:var\(--nb-kinari\)'

echo "[NB-19] .notebook-table の高さは (行数 + 1) × g（見出し 1 行 + 本文 3 行 → 170px）で、はみ出しは横にスクロールする"
grep -qE "<div class=${q}notebook-table${q} style=${q}height:170px${q}><table>" "$page"
rule '\.notebook \.notebook-table' 'margin-block:var\(--nb-gap\) 0'
rule '\.notebook \.notebook-table' 'padding-bottom:var\(--nb-gap\)'
rule '\.notebook \.notebook-table' 'overflow-x:auto'
rule '\.notebook \.notebook-table' 'overflow-y:hidden'

echo "[NB-20] 単独の画像は <p> に包まれず、文中の画像はビルドを止める"
grep -qE '^ *wrapStandAloneImageWithinParagraph *= *false *$' hugo.toml
not grep -qE '<p><figure' "$page"
fails_with inline testdata/broken/inline-image sample.png '文中'
