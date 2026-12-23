# 本番と同じ設定でビルドした結果と CSS を確かめる（docs/spec/foundation.adoc・notes.adoc・site.adoc・top.adoc・about.adoc・works.adoc）
root=$(git rev-parse --show-toplevel)
cd "$root"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 本番と同じ設定（build と同じ引数）で一時ディレクトリにビルドして確かめる。
# public/ に書かないので、開いている dev（hugo server）や配信用の public/ を上書きしない
pub=$tmp/public
hugo build --gc --minify --panicOnWarning --destination "$pub" > /dev/null
cd "$pub"

echo "[FNT-04] CSS が参照するフォントと、そのライセンス文書が配信される"
css=$(find css -name 'site*.css' | head -n 1)
test -n "$css"
for name in noto-sans-jp/NotoSansJP noto-serif-jp/NotoSerifJP; do
  font=$(grep -oE "url\\([\"]?[^\")]*${name#*/}-Regular\\.otf[\"]?\\)" "$css" | sed -E 's/url\(["]?([^")]*)["]?\)/\1/')
  test -n "$font"
  test -f "css/$font"
  test -f "vendor/${name%/*}/OFL.txt"
done

echo "[VND-03] Open Props のライセンス文書が配信される"
test -f vendor/open-props/LICENSE

# --- ノートの欄 ---
# 検査用のノートは testdata/ に置き、本番の content/ には入れない。
# content/notes/_index.md に検査用のノートを足した一時的なサイトをビルドして確かめる
cd "$root"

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
test -f "$pub/notes/index.html"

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
not grep -qF "notebook" "$pub/index.html"
selectors=$(grep -oE '(^|[}])[^{}]+\{' <<< "$nb" | sed -E 's/^[}]//; s/\{$//; :a; s/\([^()]*\)//g; ta' | tr ',' '\n')
if grep -vE '^\.notebook([ .:>[]|$)' <<< "$selectors"; then
  echo "↑ .notebook で始まらないセレクタ" >&2
  exit 1
fi
grep -qF '(resources.Get "css/notebook.css")' layouts/_partials/head.html
grep -qF '.notebook' "$(find "$pub/css" -name 'site*.css' | head -n 1)"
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

echo "[NB-12] この欄に演出はない（animation・transition・@keyframes・main の中のアイランドがない）"
not grep -qE 'animation|transition|@keyframes' "$nb_css"
# ヘッダーのサイト内の設定（SITE-13）は欄の外なので、main の中だけを見る
for f in "$s/notes/index.html" "$page"; do
  not grep -qF "data-elm-island" <<< "$(tr '\n' ' ' < "$f" | grep -oE '<main[ >].*</main>')"
done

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

# --- サイト全体・Top・About・Works・Credits（docs/spec/site.adoc・top.adoc・about.adoc・works.adoc） ---
# 本番のビルド結果（$pub、baseURL は /）を確かめる。minify で属性の引用符が省かれるので、値は attr で取り出す
mapfile -t pages < <(find "$pub" -name '*.html' | sort)

# attr <属性名>：標準入力の HTML から、その属性の値を出現順に 1 行ずつ出す（引用符のあり・なしの両方）
attr() {
  grep -oE "[ <]$1=(\"[^\"]*\"|'[^']*'|[^\"' >]+)" | sed -E "s/^[ <]$1=//; s/^[\"']//; s/[\"']$//"
}
# part <タグ> <ファイル>：最初の <タグ …>…</タグ> を 1 行にして出す
part() {
  tr "\n" " " < "$2" | grep -oE "<$1[ >].*</$1>"
}
# check_links <public> <baseURL のパス>：サイト内の href・src がすべて public の中のファイルに解決する（SITE-10）。
# 解決しないリンクを「ページ → リンク先」で出し、1 つでもあれば失敗する
check_links() {
  local root=$1 base=$2 f v path bad=0
  while IFS= read -r f; do
    while IFS= read -r v; do
      case $v in
        https:* | http:* | mailto:* | data:* | //* | '#'*) continue ;;
      esac
      v=${v%%#*}
      v=${v%%\?*}
      [ -n "$v" ] || continue
      if [[ $v == "$base"* ]]; then
        path=$root/${v#"$base"}
      elif [[ $v == /* ]]; then
        path=/nonexistent # baseURL の外を指す絶対パス
      else
        path=$(dirname "$f")/$v
      fi
      [[ $path == */ || -d $path ]] && path=${path%/}/index.html
      if [ ! -f "$path" ]; then
        echo "リンク切れ：${f#"$root"/} → $v" >&2
        bad=1
      fi
    done < <(attr '(href|src)' < "$f")
  done < <(find "$root" -name '*.html')
  return "$bad"
}
# check_anchors <public>：ページ内のリンク（#…）に対応する id がある（SITE-11）
check_anchors() {
  local f a bad=0
  while IFS= read -r f; do
    while IFS= read -r a; do
      if ! grep -qxF -- "$a" <<< "$(attr id < "$f")"; then
        echo "ページ内のリンク切れ：${f#"$1"/} → #$a" >&2
        bad=1
      fi
    done < <(attr href < "$f" | sed -nE 's/^#(.+)$/\1/p')
  done < <(find "$1" -name '*.html')
  return "$bad"
}

# variant <名前>：本番の content/・data/・hugo.toml を $tmp/v-<名前>/ に写す。呼び出し側が書き換えてから build_variant でビルドする
variant() {
  local d=$tmp/v-$1
  mkdir -p "$d"
  cp -r content data hugo.toml "$d/"
}
# build_variant <名前>：写した content/・data/・hugo.toml でビルドする（失敗したら非 0。エラーは $tmp/v-<名前>/stderr）
build_variant() {
  local d=$tmp/v-$1
  printf '\n[[module.mounts]]\n  source = "%s"\n  target = "data"\n' "$d/data" >> "$d/hugo.toml"
  hugo build --minify --panicOnWarning --config "$d/hugo.toml" --contentDir "$d/content" \
    --destination "$d/public" > /dev/null 2> "$d/stderr"
}
# variant_fails <名前> <エラー文の語>：ビルドが失敗し、エラー文にその語がある
variant_fails() {
  if build_variant "$1"; then
    echo "ビルドが失敗するはずの一時サイトでビルドが通った：$1" >&2
    exit 1
  fi
  grep -qF "$2" "$tmp/v-$1/stderr"
}

echo "[SITE-01] Top・About・Works・Notes・404・Credits・予定のページが出力される"
for f in index.html about/index.html works/index.html notes/index.html 404.html credits/index.html schedule/index.html; do
  test -f "$pub/$f"
done

echo "[SITE-02] すべてのページの <header> の <nav> に、サイト名と About・Works・Notes がこの順にある"
for f in "${pages[@]}"; do
  test "$(part header "$f" | attr href | tr '\n' ' ')" = "/ /about/ /works/ /notes/ "
done

echo "[SITE-03] 今いるページに aria-current=\"page\"、親の欄に aria-current=\"true\"。Top と 404 にはない"
grep -qE "<a href=$q/about/$q aria-current=${q}page$q>" "$pub/about/index.html"
grep -qE "<a href=$q/works/$q aria-current=${q}page$q>" "$pub/works/index.html"
grep -qE "<a href=$q/works/$q aria-current=${q}true$q>" "$pub/works/action-3d/index.html"
not grep -qF 'aria-current' "$pub/index.html" "$pub/404.html"

echo "[SITE-04] 共通の枠のテンプレートは <script> と on… 属性を持たない"
not grep -qE '<script| on[a-z]+=' layouts/_partials/site-header.html layouts/_partials/site-footer.html

echo "[SITE-05] すべてのページの <footer> に、外部リンクが置き場所の順にあり、© がある"
social=$(sed -nE '/^\[\[params\.social\]\]/,/^$/ s/^ *url *= *"([^"]+)" *$/\1/p' hugo.toml | tr '\n' ' ')
test "$(wc -w <<< "$social")" -eq 6
for f in "${pages[@]}"; do
  footer=$(part footer "$f")
  test "$(attr href <<< "$footer" | grep -E '^https://' | tr '\n' ' ')" = "$social"
  grep -qF '©' <<< "$footer"
done

echo "[SITE-06] layouts/ に外部リンクの URL を直接書かず、置き場所の X の URL を変えると全ページのフッターと About が変わる"
not grep -rqE 'x\.com|youtube\.com|pixiv\.net|github\.com|g-2-yama\.github\.io' layouts/

variant x-moved
sed -i 's#^  url = "https://x.com/nh7cs"$#  url = "https://x.com/new"#' "$tmp/v-x-moved/hugo.toml"
build_variant x-moved
while IFS= read -r f; do
  grep -qxF https://x.com/new <<< "$(part footer "$f" | attr href)"
done < <(find "$tmp/v-x-moved/public" -name '*.html')
grep -qxF https://x.com/new <<< "$(part main "$tmp/v-x-moved/public/about/index.html" | attr href)"
not grep -rqF x.com/nh7cs "$tmp/v-x-moved/public" --include=*.html

echo "[SITE-07] 外部リンクの url は https:// で始まり key は重複せず、すべての外部リンクに target=\"_blank\" と rel=\"noopener\" があり noreferrer はない"
keys=$(sed -nE '/^\[\[params\.social\]\]/,/^$/ s/^ *key *= *"([^"]+)" *$/\1/p' hugo.toml)
test -z "$(sort <<< "$keys" | uniq -d)"
for u in $social; do [[ $u == https://* ]]; done
for f in "${pages[@]}"; do
  while IFS= read -r a; do
    grep -qE "target=${q}_blank$q" <<< "$a"
    grep -qE "rel=${q}noopener$q" <<< "$a"
  done < <(grep -oE "<a [^>]*href=${q}https://[^>]*>" "$f")
  not grep -qiF noreferrer "$f"
done
not notes_site http testdata/broken/http-link.md
grep -qF 'リンク（http://example.com/）は https:// にします' "$tmp/http/stderr"

echo "[SITE-08] 404 に見出し・/ と /works/ と /notes/ への絶対パスのリンク・noindex がある"
grep -qF '<h1>ページが見つかりません</h1>' "$pub/404.html"
main404=$(part main "$pub/404.html" | attr href | tr '\n' ' ')
test "$main404" = "/ /works/ /notes/ "
grep -qE "<meta name=${q}robots$q content=${q}noindex$q>" "$pub/404.html"

echo "[SITE-09] すべてのページに中身のある <meta name=\"description\"> があり、description・作品の summary・サイトの既定の説明の順に選ぶ"
for f in "${pages[@]}"; do
  grep -qE "<meta name=${q}description$q content=(\"[^\"]+\"|[^\" >]+)>" "$f"
done
grep -qF 'content="サークルのチームで作った 3D アクションゲーム。（仮の文）"' "$pub/works/action-3d/index.html"
default_description=$(sed -nE 's/^  description = "(.*)"$/\1/p' hugo.toml)
test -n "$default_description"
grep -qF "content=\"$default_description\"" "$pub/notes/index.html" || grep -qF "content=$default_description>" "$pub/notes/index.html"
grep -qE "content=${q}原凪利（nnna1224）の自己紹介" "$pub/about/index.html"

echo "[SITE-10] サイト内のリンクがすべて解決する（baseURL が / とサブパスの両方。リンク切れの見本で失敗する）"
check_links "$pub" /
sub=$tmp/subpath
hugo build --minify --panicOnWarning --baseURL https://example.com/portfolio/ --destination "$sub" > /dev/null
check_links "$sub" /portfolio/
grep -qE "<a class=${q}site-name$q href=$q/portfolio/$q>" "$sub/index.html"
typo=$tmp/typo
mkdir -p "$typo/content"
cp -r content/. "$typo/content/"
cp testdata/broken/site/typo-link.md "$typo/content/notes/"
hugo build --minify --panicOnWarning --contentDir "$typo/content" --destination "$typo/public" > /dev/null
not check_links "$typo/public" / 2> "$typo/stderr"
grep -qF 'notes/typo-link/index.html → /works/typo/' "$typo/stderr"

echo "[SITE-11] ページ内のリンクに対応する id がある（リンク切れの見本で失敗する）"
check_anchors "$pub"
not check_anchors "$typo/public" 2> "$typo/anchors"
grep -qF 'notes/typo-link/index.html → #skils' "$typo/anchors"


echo "[TOP-01] Top の main に <h1> が 1 つあり、本名とハンドル名を含む"
top=$(part main "$pub/index.html")
test "$(grep -oE '<h1[ >]' <<< "$top" | wc -l)" -eq 1
grep -qE '<h1[^>]*>原凪利 <span[^>]*>nnna1224</span></h1>' <<< "$top"

echo "[TOP-02] <h1> の直後に、改行を含まない空でない肩書きがある"
grep -qE "</h1><p class=\"([^\"]* )?tagline\">[^<]+</p>" <<< "$top"

echo "[TOP-03] 経験は 3〜8 項目で、範囲の外か重複ならビルドが失敗する"
n=$(grep -oE "<ul class=${q}focus$q>(<li><strong>[^<]*</strong>( <span>[^<]+</span>)?</li>)*" <<< "$top" | grep -oF "<li>" | wc -l)
test "$n" -ge 3 && test "$n" -le 8
# focus <名前> <残す項目の数> <2 項目目の名前を 1 項目目と同じにするか>：経験を書き換えた一時サイトの元を作る
focus() {
  variant "$1"
  awk -v keep="$2" -v dup="$3" '
    /^  \[\[params\.top\.focus\]\]/ { n++; skip = n > keep }
    /^ *\[|^ *# / && !/^  \[\[params\.top\.focus\]\]/ { skip = 0 }
    skip { next }
    dup && /^    name = / && n == 2 { print "    name = \"ゲームプログラミング\""; next }
    { print }' hugo.toml > "$tmp/v-$1/hugo.toml"
}
focus focus-3 3 0 && build_variant focus-3
focus focus-8 8 0 && build_variant focus-8
focus focus-2 2 0 && variant_fails focus-2 '経験は 3〜8 項目にします（2 項目）'
focus focus-9 8 0
printf '\n[[params.top.focus]]\n  name = "9 項目目"\n  description = "見本"\n' >> "$tmp/v-focus-9/hugo.toml"
variant_fails focus-9 '経験は 3〜8 項目にします（9 項目）'
focus focus-dup 8 1 && variant_fails focus-dup '経験の name が重複'

# works_site <名前> <作品…>：作品の欄だけのサイトを $tmp/works-<名前> にビルドする（失敗したら非 0）
works_site() {
  local out=$tmp/works-$1
  shift
  mkdir -p "$out/content/works"
  cp content/works/_index.md "$out/content/works/"
  [ $# -eq 0 ] || cp -r "$@" "$out/content/works/"
  hugo build --minify --panicOnWarning \
    --contentDir "$out/content" --destination "$out/public" > /dev/null 2> "$out/stderr"
}
# works_fails <見本> <エラー文の語>：ビルドが失敗し、作品のパスとエラー文の固有の語を示す
works_fails() {
  local name
  name=$(basename "$1")
  if works_site "$name" "$1"; then
    echo "ビルドが失敗するはずの作品でビルドが通った：$1" >&2
    exit 1
  fi
  grep -qF "works/$name: " "$tmp/works-$name/stderr"
  grep -qF "$2" "$tmp/works-$name/stderr"
}
# cards <HTML ファイル>：Top の代表作のカードのリンク先を順に、空白区切りで出す
cards() {
  part main "$1" | grep -oE "<a class=${q}work-card$q href=[^>]*>" | attr href | tr '\n' ' '
}
b=testdata/broken/works
fw=testdata/featured/order-weight

echo "[TOP-04] 代表作のカードは weight → 日付 → 題名の順で、サムネイル・題名・種類・概要・担当を持ち、下書きと weight 0 以下を扱う"
test "$(cards "$pub/index.html")" = "/works/action-3d/ /works/g2-site/ /works/mt-research/ "
for s in '<img class=' '3D アクションゲーム（サンプル）' 'ゲーム · ' 'サークルのチームで作った' '担当：'; do
  grep -qF "$s" <<< "$top"
done
works_site featured-weight $fw/*
test "$(cards "$tmp/works-featured-weight/public/index.html")" = "/works/w1/ /works/w2/ /works/none/ "
works_site featured-date testdata/featured/order-date/*
test "$(cards "$tmp/works-featured-date/public/index.html")" = "/works/ended-new/ /works/ongoing/ /works/ended-old/ "
works_fails $b/weight-zero 'weight は 1 以上で書きます'

echo "[TOP-05] 代表作が 0 本なら作品のカードを出さず、/works/ へのリンクは出す"
works_site no-featured testdata/works/sample-text
works_site empty
for f in "$tmp/works-no-featured/public/index.html" "$tmp/works-empty/public/index.html"; do
  not grep -qF 'work-cards' <<< "$(part main "$f")"
  grep -qxF /works/ <<< "$(part main "$f" | attr href)"
done

echo "[TOP-06] Top の main に /about/ と /works/ へのリンクがある"
grep -qxF /about/ <<< "$(attr href <<< "$top")"
grep -qxF /works/ <<< "$(attr href <<< "$top")"

echo "[TOP-11] Top は 身分証カード（h1）→ 作品 → コンタクト の順"
test "$(grep -oE "<h1|<section class=(\"[^\"]*\"|[^ >]*) id=$q?[a-z]+" <<< "$top" | sed -E "s/.*id=[\"]?//" | tr "\n" " ")" = "<h1 works contact "

echo "[TOP-14] コンタクトに、params.top.contact.keys の順で外部リンク（新しいタブ・noopener）がある"
want=""
for k in $(sed -nE 's/^ *keys = \[(.*)\]$/\1/p' hugo.toml | tr -d '",'); do
  want+="$(awk -v k="$k" '/^\[\[params.social\]\]/{f=0} $0 ~ "key = \""k"\"" {f=1} f && /url = /{gsub(/.*url = "|"$/, ""); print; exit}' hugo.toml) "
done
contact=$(sed -E "s#.*<section class=${q}[^>]*contact${q} id=${q}contact[^>]*>##; s#</section>.*##" <<< "$top")
test "$(attr href <<< "$contact" | grep '^https://' | tr '\n' ' ')" = "$want"
test "$(grep -oF 'rel=noopener' <<< "$contact" | wc -l)" -eq "$(wc -w <<< "$want")"

echo "[SITE-13] すべてのページのヘッダーに、サイト内の設定のアイランド（端末に保存する）がある"
for f in "${pages[@]}"; do
  part header "$f" | grep -qE "data-elm-island=$q?Islands.Settings$q? data-storage=$q?site-settings"
done

echo "[SITE-15] ヘッダーはスクロールしても画面の上に付いたまま（sticky・top:0・地色・前面）で、ページ内の飛び先はヘッダーの高さだけ下げる"
site_css=$(squash assets/css/main.css)
for d in 'position:sticky' 'top:0' 'z-index:' 'background-color:var\(--site-paper\)'; do
  grep -qE "(^|[}])\.site-header\{[^}]*$d" <<< "$site_css"
done
grep -qE '(^|[}])html\{[^}]*scroll-padding-top:var\(--header-h\)' <<< "$site_css"

echo "[AB-01] About の <h2> が README の節の順で、それぞれに id があり、折りたたまない"
about=$(part main "$pub/about/index.html")
h2=$(grep -oE '<h2 id=[^>]+>[^<]+' <<< "$about" | sed -E 's/.*>//' | tr '\n' ' ')
test "$h2" = "自己紹介 何をしているか 研究 経験 技術スタック 活動の年表 外部リンク "
not grep -qF '<details' <<< "$about"
# about_section <id>：About の、その id の <h2> から次の <h2> の手前まで
about_section() {
  sed -E "s#.*<h2 id=$1>##; s#<h2 .*##" <<< "$about"
}

echo "[AB-02] 自己紹介に所属・分野・関心の語と、G^2 の外部リンクがある"
intro=$(about_section intro)
for s in 山梨大学 コンピュータ科学 自然言語処理 UI/UXデザイン ゲーム開発 Webインフラ 体験; do
  grep -qF "$s" <<< "$intro"
done
grep -qxF "$(sed -nE '/^ *key *= *"g2"/,/url/ s/^ *url *= *"([^"]+)"$/\1/p' hugo.toml)" <<< "$(attr href <<< "$intro")"

echo "[AB-03] 何をしているかに README の 6 項目が、名前を先頭の <strong> にして並ぶ"
whatido=$(about_section what-i-do | grep -oE '<li><strong>[^<]+</strong>' | sed -E 's#<li><strong>##; s#</strong>##' | tr '\n' '/')
test "$whatido" = "UI/UX デザイン/イラスト・ビジュアル素材制作/ゲームシステムプログラミング/Web・開発インフラ/文章作品(小説など)/部員の研修・教育/"

echo "[AB-04] 研究の節は、研究の作品があればそのページへリンクし、なければリンクを出さない"
grep -qxF /works/mt-research/ <<< "$(about_section research | attr href)"
variant no-research
rm -r "$tmp/v-no-research/content/works/mt-research"
sed -i '/^work = "mt-research"$/d' "$tmp/v-no-research/data/timeline.toml"
build_variant no-research
about_nr=$(part main "$tmp/v-no-research/public/about/index.html")
not grep -qF '<a ' <<< "$(sed -E 's#.*<h2 id=research>##; s#<h2 .*##' <<< "$about_nr")"

echo "[AB-05] 経験に、アルバイトの詳細非公開と、サークルの代表の経験がある"
experience=$(about_section experience)
for s in 詳細 公開 代表; do
  grep -qF "$s" <<< "$experience"
done

echo "[AB-06] 年表は始まりの新しい順に並び、期間の表示（現在・同じ月）と作品ページへのリンクを持つ"
grep -qF '<td>2024年11月</td><td><a href=/works/music-game/>音楽ゲーム制作</a>' <<< "$about"
rows=$(grep -oE '<td>[0-9]{4}年[0-9]+月[^<]*</td>' <<< "$about" | sed -E 's#</?td>##g' | tr '\n' '|')
test "$rows" = "2026年4月 - 現在|2026年3月 - 現在|2025年11月 - 2025年12月|2025年4月 - 現在|2024年11月 - 2025年10月|2024年11月|2024年10月 - 現在|"

echo "[AB-07] 技術スタックは Main・Experienced・Familiar の順で、分野ごとに名前をリストの項目で並べる（外部の画像を使わない）"
test "$(grep -oE '<h3>(Main|Experienced|Familiar)</h3>' <<< "$about" | tr '\n' ' ')" = "<h3>Main</h3> <h3>Experienced</h3> <h3>Familiar</h3> "
grep -qE "<dt>言語</dt><dd><ul class=${q}skill-names$q><li>Rust</li><li>Python</li>" <<< "$about"
test "$(about_section skills | grep -oF '<li>' | wc -l)" -eq "$(grep -c '^\[\[skills\]\]$' data/skills.toml)"
not grep -rqF 'skillicons' layouts/ data/ "$pub"
not grep -qF '<img' <<< "$(about_section skills)"

echo "[AB-08] About の外部リンクの節に、置き場所の全 URL がある"
test "$(about_section links | attr href | tr '\n' ' ')" = "$social"

echo "[AB-09] 技術の名前が段階をまたいで重複するとビルドが失敗し、名前を示す"
variant skills-dup
printf '\n[[skills]]\nname = "Python"\nlevel = "Experienced"\nfield = "言語"\n' >> "$tmp/v-skills-dup/data/skills.toml"
variant_fails skills-dup '技術 Python が重複しています'

echo "[AB-10] 活動の start・end の形が違うか end が start より前ならビルドが失敗する（同じ月は通る：本番の音楽ゲーム）"
variant bad-month
sed -i 's/^start = "2024-10"$/start = "2024-1"/' "$tmp/v-bad-month/data/timeline.toml"
variant_fails bad-month 'start は YYYY-MM の形で書きます'
variant end-before
sed -i 's/^end = "2025-12"$/end = "2025-04"/' "$tmp/v-end-before/data/timeline.toml"
variant_fails end-before 'end（2025-04）が start（2025-11）より前です'

echo "[AB-11] 活動の work が存在しない作品か下書きの作品を指すとビルドが失敗する"
variant work-typo
sed -i 's/^work = "music-game"$/work = "typo"/' "$tmp/v-work-typo/data/timeline.toml"
variant_fails work-typo 'work（typo）の作品がないか、下書きです'
variant work-draft
cp -r testdata/works/sample-draft "$tmp/v-work-draft/content/works/"
sed -i 's/^work = "music-game"$/work = "sample-draft"/' "$tmp/v-work-draft/data/timeline.toml"
variant_fails work-draft 'work（sample-draft）の作品がないか、下書きです'

echo "[SITE-12][CR-05] すべてのページの <footer> に /credits/ へのリンクがあり、ヘッダーのナビにはない"
for f in "${pages[@]}"; do
  grep -qxF /credits/ <<< "$(part footer "$f" | attr href)"
  not grep -qxF /credits/ <<< "$(part header "$f" | attr href)"
done

credits=$(part main "$pub/credits/index.html")
# credits_section <id>：Credits の、その id の <h2> から次の <h2> の手前まで
credits_section() {
  sed -E "s#.*<h2 id=$1>##; s#<h2 .*##" <<< "$credits"
}
echo "[CR-01] Credits の <h2> が 3 つの節の順で、それぞれに id がある"
test "$(grep -oE '<h2 id=[a-z]+>[^<]+' <<< "$credits" | sed -E 's/.*>//' | tr '\n' ' ')" = "第三者の配布物とライセンス 外部サービスとプライバシー 作品の利用条件 "

echo "[CR-02] 第三者の配布物の節に Open Props と Noto Sans JP・Noto Serif JP、ライセンス文書へのリンクがあり、文書が配信される"
licenses=$(credits_section licenses)
grep -qF 'Open Props' <<< "$licenses"
grep -qF 'Noto Sans JP' <<< "$licenses"
grep -qF 'Noto Serif JP' <<< "$licenses"
for l in /vendor/open-props/LICENSE /vendor/noto-sans-jp/OFL.txt /vendor/noto-serif-jp/OFL.txt; do
  grep -qxF "$l" <<< "$(attr href <<< "$licenses")"
  test -f "$pub$l"
done

echo "[CR-03] 外部サービスの節に youtube-nocookie.com・calendar.google.com と、新しいタブで開く Google プライバシーポリシーへのリンクがある"
privacy=$(credits_section privacy)
grep -qF 'youtube-nocookie.com' <<< "$privacy"
grep -qF 'calendar.google.com' <<< "$privacy"
grep -qE "<a href=${q}https://policies.google.com/privacy$q target=${q}_blank$q rel=${q}noopener$q>" <<< "$privacy"

echo "[CR-04] 作品の利用条件の節に空でない文がある"
grep -qE '<p>[^<]+</p>' <<< "$(credits_section terms)"

# --- 作品（works.adoc）：見本の作品だけの一時サイトと、ビルドが失敗するはずの見本 ---
works_site samples testdata/works/*
w=$tmp/works-samples/public

echo "[WK-01] 一覧と各作品のページが出力される"
for f in works/index.html works/sample-image/index.html works/sample-text/index.html works/sample-emoji/index.html; do
  test -f "$w/$f"
done

echo "[WK-02] 一覧は種類の順にまとまり、作品のある種類だけ見出しと目次を持ち、0 件なら文言を出す"
list=$(part main "$w/works/index.html")
test "$(grep -oE '<h2 id=[a-z]+>' <<< "$list" | tr '\n' ' ')" = "<h2 id=game> <h2 id=writing> "
test "$(grep -oE '<nav aria-label=種類>.*</nav>' <<< "$list" | attr href | tr '\n' ' ')" = "#game #writing "
grep -qF 'まだ作品はありません' "$tmp/works-empty/public/works/index.html"

echo "[WK-03] まとまりの中は制作中を先に、次に終了した作品を end の新しい順に並べる"
test "$(grep -oE '<h2 id=game>.*<h2 id=writing>' <<< "$list" | grep -oE "work-card$q href=[^>]+" | attr href | tr '\n' ' ')" = "/works/sample-image/ /works/sample-emoji/ "
test "$(part main "$tmp/works-featured-date/public/works/index.html" | grep -oE "work-card$q href=[^>]+" | attr href | tr '\n' ' ')" = "/works/ongoing/ /works/ended-new/ /works/ended-old/ "

echo "[WK-04] 種類が一覧にない作品でビルドが失敗する"
works_fails $b/bad-kind 'kind（other）は種類の一覧にありません'

echo "[WK-05] 必須の項目がない作品でビルドが失敗し、同じ欠けのある下書きは通る"
works_fails $b/no-summary 'summary がありません'
# 本番の見本（sample-text）から必須の項目を 1 つずつ消した作品
for field in title kind start team_size hero; do
  missing=$tmp/missing/missing-$field
  mkdir -p "$missing"
  awk -v f="$field" '$0 ~ "^" f ":" { skip = 1; next } skip && /^  / { next } { skip = 0; print }' \
    testdata/works/sample-text/index.md > "$missing/index.md"
  works_fails "$missing" "$field がありません"
done

echo "[WK-06] 期間の境界：start = end は通り、end が start より前と形の違う月はビルドが失敗する"
grep -qF '<dd>2024年11月</dd>' "$w/works/sample-emoji/index.html"
works_fails $b/end-before-start 'end（2024-04）が start（2024-11）より前です'
works_fails $b/bad-month 'start は YYYY-MM の形で書きます'

echo "[WK-07] チーム制作で roles のない作品でビルドが失敗し、個人制作とチーム制作の表示が出る"
works_fails $b/team-no-roles 'roles がありません'
works_fails $b/team-zero 'team_size は 1 以上の整数で書きます'
grep -qF '<dd>個人制作</dd>' "$w/works/sample-text/index.html"
grep -qF '<dd>チーム制作（5 人）</dd>' "$w/works/sample-image/index.html"

echo "[WK-08] hero の 3 つの形（画像・文章・絵文字）を表示し、形が 2 つ・画像がない・空の alt と text でビルドが失敗する"
grep -qE "<img class=${q}hero hero-thumb$q [^>]*alt=見本の画像" "$w/works/index.html"
grep -qF '冬の短編' "$w/works/sample-text/index.html"
grep -qE "<span role=img aria-label=本>📖</span>" "$w/works/sample-emoji/index.html"
works_fails $b/hero-two-forms 'hero は image・text・emoji のどれか 1 つだけを書きます'
works_fails $b/hero-missing-image 'hero.image（nothing.png）は作品のディレクトリにある画像'
works_fails $b/hero-empty-alt 'hero.alt がありません'
works_fails $b/hero-image-empty-alt 'hero.alt がありません'
works_fails $b/hero-empty-text 'hero.text が空です'
works_fails $b/hero-no-form 'hero は image・text・emoji のどれか 1 つだけを書きます'

echo "[WK-09] 作品ページの main は先頭のメディア（動画があれば iframe）から始まる"
grep -qE "<main class=${q}page work$q><iframe " "$w/works/sample-image/index.html"
grep -qE "<main class=${q}page work$q><div class=${q}hero hero-text$q>" "$w/works/sample-text/index.html"

echo "[WK-10] 未知の type・// で始まる url のリンクでビルドが失敗し、label のないリンクは type の既定の名前になる"
works_fails $b/bad-link 'links の type（homepage）'
works_fails $b/link-protocol-relative 'links の url（//evil.example/）'
works_fails $b/link-http 'links の url（http://example.com/）'
grep -qE "<a href=https://example.com/play target=_blank rel=noopener>遊ぶ</a>" "$w/works/sample-image/index.html"

echo "[WK-11] genre・tech・links がない作品には、その行がない"
plain_work=$(part main "$w/works/sample-text/index.html")
not grep -qE '<dt>(ジャンル|使用技術)</dt>' <<< "$plain_work"
not grep -qF '<ul' <<< "$(sed -E 's#<div class=prose>.*##' <<< "$plain_work")"

echo "[WK-12] 一覧のサムネイルは Hugo の画像処理で作った、元より小さい画像"
thumb=$(grep -oE "<img class=${q}hero hero-thumb$q [^>]*alt=見本の画像[^>]*>" "$w/works/index.html")
not grep -qF 'shot.png' <<< "$(attr src <<< "$thumb")"
test "$(attr width <<< "$thumb")" -lt 1200 # testdata/works/sample-image/shot.png の幅

echo "[WK-13] 下書きの作品はビルド結果に出ない"
test ! -e "$w/works/sample-draft"
not grep -qF sample-draft "$w/works/index.html"

echo "[WK-14] featured で下書きでない作品は 3 本まで。4 本でビルドが失敗し、4 本目が下書きなら通る"
works_site featured-draft $fw/* testdata/featured/draft-extra
test "$(cards "$tmp/works-featured-draft/public/index.html")" = "/works/w1/ /works/w2/ /works/none/ "
not works_site featured-4 $fw/* testdata/broken/featured/extra
grep -qF 'featured の作品は 3 本以下にします（4 本' "$tmp/works-featured-4/stderr"

echo "[WK-15] 期間は、終了・同じ月・制作中の形で表示する"
grep -qF '<dd>2024年11月 - 2025年10月</dd>' "$w/works/sample-image/index.html"
grep -qF '<dd>2026年3月 - 制作中</dd>' "$w/works/sample-text/index.html"
grep -qF '2026年3月 - 制作中' "$w/works/index.html"

echo "[WK-16] 動画は youtube-nocookie.com の iframe（遅延読み込み・title・自動再生なし）で、Referer を消さず、ID 以外の video でビルドが失敗する"
iframe=$(grep -oE '<iframe [^>]*>' "$w/works/sample-image/index.html")
grep -qE "src=${q}https://www.youtube-nocookie.com/embed/abcDEF12345$q( |>)" <<< "$iframe" # 問い合わせのパラメータを付けない
grep -qE "loading=${q}lazy$q" <<< "$iframe"
grep -qF 'title="画像と動画の見本 の動画"' <<< "$iframe"
not grep -qF 'autoplay' <<< "$iframe"
works_site video testdata/video/*
grep -qE "src=${q}https://www.youtube-nocookie.com/embed/a$q" "$tmp/works-video/public/works/one-char/index.html"
grep -qE "src=${q}https://www.youtube-nocookie.com/embed/abc_-9$q" "$tmp/works-video/public/works/symbols/index.html"
for v in video-url video-empty video-plus video-slash; do
  works_fails "$b/$v" 'video は YouTube の動画 ID'
done
# referrer_ok <ファイル…>：iframe の referrerpolicy と <meta name="referrer"> に、Referer を消す値（no-referrer・same-origin）がない
referrer_ok() {
  not grep -qiE "(referrerpolicy=|<meta name=[\"']?referrer[\"']? content=)[\"']?([a-z-]+, *)*(no-referrer|same-origin)([\"' ,>]|$)" "$@"
}
for f in "${pages[@]}" "$w/works/sample-image/index.html" testdata/broken/referrer/allowed.html; do
  referrer_ok "$f"
done
not referrer_ok testdata/broken/referrer/same-origin.html
not referrer_ok testdata/broken/referrer/meta-no-referrer.html
not grep -qiE 'Referrer-Policy:.*(no-referrer|same-origin)([ ,]|$)' static/_headers 2> /dev/null
# プレーヤーは最小 200×200px で、上に要素を重ねず（擬似要素を作らない）、CSS で改変しない（filter・transform など）
main_css=$(squash assets/css/main.css)
grep -qE '(^|[}])[^{}]*\.work-video[^{}]*\{[^}]*min-width:200px' <<< "$main_css"
grep -qE '(^|[}])[^{}]*\.work-video[^{}]*\{[^}]*min-height:200px' <<< "$main_css"
not grep -qE '\.work-video[^{}]*::?(before|after)' <<< "$main_css"
not grep -qE '(^|[}])[^{}]*\.work-video[^{}]*\{[^}]*(filter|transform|clip|mask|opacity|mix-blend-mode|position):' <<< "$main_css"
not grep -qE "position:(absolute|fixed)" <<< "$main_css" # プレーヤーの上に重ねられる要素を作らない

echo "[SC-01] 予定のページに、Google カレンダーの埋め込み（calendar.google.com に固定、ID と時間帯だけ）の iframe が 1 つある"
sched=$(part main "$pub/schedule/index.html")
test "$(grep -oF '<iframe' <<< "$sched" | wc -l)" -eq 1
# 期待する src は hugo.toml の ID から組み立てる（@ と # は URL の中で %40・%23 になる）
cal=$(sed -nE 's/^ *calendar = "(.*)"$/\1/p' hugo.toml)
cal=${cal//@/%40}
cal=${cal//#/%23}
cal=${cal//./\\.}
grep -qE "<iframe src=${q}https://calendar\.google\.com/calendar/embed\?ctz=Asia%2FTokyo&(amp;)?src=$cal$q" <<< "$sched"

echo "[SC-02] iframe は遅延読み込みで title を持ち、幅・高さの下限は 500px（狭い画面では横にスクロール）。Referer を消さない"
iframe=$(grep -oE '<iframe [^>]*>' <<< "$sched")
grep -qE "loading=${q}lazy$q" <<< "$iframe"
grep -qE 'title="[^"]+"' <<< "$iframe"
not grep -qF 'referrerpolicy' <<< "$iframe"
grep -qE '\.schedule-frame iframe\{[^}]*min-width:500px' <<< "$main_css"
grep -qE '\.schedule-frame iframe\{[^}]*height:max\(500px' <<< "$main_css"
grep -qE '\.schedule-frame\{[^}]*overflow-x:auto' <<< "$main_css"

echo "[SC-03] カレンダーの ID でない値（URL など）ではビルドが失敗する"
variant sc-url
sed -i 's#^  calendar = .*#  calendar = "https://evil.example/x"#' "$tmp/v-sc-url/hugo.toml"
variant_fails sc-url 'Google カレンダーの ID'
