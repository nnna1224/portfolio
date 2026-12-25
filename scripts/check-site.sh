# 本番と同じ設定でビルドした結果と CSS を確かめる（docs/spec/foundation.adoc・site.adoc・top.adoc・about.adoc・works.adoc・schedule.adoc）
root=$(git rev-parse --show-toplevel)
cd "$root"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 本番と同じ設定（build と同じ引数。空の一時ディレクトリに出すので --cleanDestinationDir は付けない）でビルドして確かめる。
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

echo "[VND-05] CSS が参照する Phosphor Icons の SVG と、そのライセンス文書が配信される"
icons=$(grep -oE "url\\([\"]?[^\")]*/phosphor-icons/[a-z-]+-light\\.svg[\"]?\\)" "$css" | sed -E 's/url\(["]?([^")]*)["]?\)/\1/')
test -n "$icons"
while read -r icon; do
  test -f "css/$icon"
done <<< "$icons"
test -f vendor/phosphor-icons/LICENSE

# --- 共通の道具 ---
cd "$root"

# CSS の検査が読む main.css：コメントなし・空白を詰めた 1 行にする（"a { b: c; }" → "a{b:c;}"、"0.13" → ".13"）
main_css=$(sed -zE 's#/\*([^*]|\*+[^*/])*\*+/##g' assets/css/main.css | tr -s ' \n\t' ' ' |
  sed -E 's/^ //; s/ ?([{};,>]) ?/\1/g; s/\( /(/g; s/ \)/)/g; s/: /:/g; s/([^0-9])0\./\1./g')
# not <コマンド…>：コマンドが失敗することを確かめる（"! コマンド" は set -e で止まらないため）
not() {
  ! "$@"
}
q='["]?' # minify は属性の引用符を省く
# attr <属性名>：標準入力の HTML から、その属性の値を出現順に 1 行ずつ出す（引用符のあり・なしの両方）
attr() {
  grep -oE "[ <]$1=(\"[^\"]*\"|'[^']*'|[^\"' >]+)" | sed -E "s/^[ <]$1=//; s/^[\"']//; s/[\"']$//"
}
# hrefs：標準入力の HTML の href を出現順に、空白区切りの 1 行で出す
hrefs() {
  attr href | tr '\n' ' '
}
# has_href <URL>：標準入力の HTML に、その href がある（入力を読み切ってから比べるので、pipefail で前段が止まらない）
has_href() {
  grep -qxF -- "$1" <<< "$(attr href)"
}
# h2_section <id>：標準入力の HTML の、その id の <h2> から次の <h2> の手前まで
h2_section() {
  sed -E "s#.*<h2 id=$1>##; s#<h2 .*##"
}

# --- サイト全体・Top・About・Works・Credits（docs/spec/site.adoc・top.adoc・about.adoc・works.adoc） ---
# 本番のビルド結果（$pub、baseURL は /）を確かめる。minify で属性の引用符が省かれるので、値は attr で取り出す
mapfile -t pages < <(find "$pub" -name '*.html' | sort)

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

# variant <名前>：本番の content/・data/・hugo.toml を $tmp/v-<名前>/ に写し、そのパスを v に入れる。呼び出し側が $v の中を書き換えてから build_variant でビルドする
variant() {
  v=$tmp/v-$1
  mkdir -p "$v"
  cp -r content data hugo.toml "$v/"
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

echo "[SITE-01] Top・About・Works・Schedule・404・Credits のページが出力され、Notes はない"
for f in index.html about/index.html works/index.html schedule/index.html 404.html credits/index.html; do
  test -f "$pub/$f"
done
test ! -e "$pub/notes"

echo "[SITE-02] すべてのページの <header> の <nav> に、サイト名と About・Works・Schedule がこの順にある"
for f in "${pages[@]}"; do
  test "$(part header "$f" | hrefs)" = "/ /about/ /works/ /schedule/ "
done

echo "[SITE-03] 今いるページに aria-current=\"page\"、親の欄に aria-current=\"true\"。Top と 404 にはない"
for p in about works schedule; do
  grep -qE "<a href=$q/$p/$q aria-current=${q}page$q>" "$pub/$p/index.html"
done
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
not grep -rqE 'x\.com|youtube\.com|pixiv\.net|github\.com|g-2-yama\.github\.io|aclanthology\.org' layouts/

variant x-moved
sed -i 's#^  url = "https://x.com/nh7cs"$#  url = "https://x.com/new"#' "$v/hugo.toml"
build_variant x-moved
while IFS= read -r f; do
  part footer "$f" | has_href https://x.com/new
done < <(find "$v/public" -name '*.html')
part main "$v/public/about/index.html" | has_href https://x.com/new
not grep -rqF x.com/nh7cs "$v/public" --include=*.html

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
# 本文のリンクの検査は、本文をそのまま出す検査用のテーマ（testdata/themes/plain-page）のページで確かめる
http=$tmp/http
mkdir -p "$http/content"
cp testdata/broken/http-link.md "$http/content/"
not hugo build --minify --panicOnWarning --themesDir testdata/themes --theme plain-page \
  --contentDir "$http/content" --destination "$http/public" > /dev/null 2> "$http/stderr"
grep -qF 'リンク（http://example.com/）は https:// にします' "$http/stderr"

echo "[SITE-08] 404 に見出し・/ と /works/ への絶対パスのリンク・noindex がある"
grep -qF '<h1>ページが見つかりません</h1>' "$pub/404.html"
test "$(part main "$pub/404.html" | hrefs)" = "/ /works/ "
grep -qE "<meta name=${q}robots$q content=${q}noindex$q>" "$pub/404.html"

echo "[SITE-09] すべてのページに中身のある <meta name=\"description\"> があり、description・作品の summary・サイトの既定の説明の順に選ぶ"
for f in "${pages[@]}"; do
  grep -qE "<meta name=${q}description$q content=(\"[^\"]+\"|[^\" >]+)>" "$f"
done
grep -qF 'content="サークルのチームで作った 3D アクションゲーム。（仮の文）"' "$pub/works/action-3d/index.html"
default_description=$(sed -nE 's/^  description = "(.*)"$/\1/p' hugo.toml)
test -n "$default_description"
grep -qF "content=\"$default_description\"" "$pub/404.html" || grep -qF "content=$default_description>" "$pub/404.html"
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
cp testdata/broken/site/typo-link.md "$typo/content/"
hugo build --minify --panicOnWarning --themesDir testdata/themes --theme plain-page --contentDir "$typo/content" --destination "$typo/public" > /dev/null
not check_links "$typo/public" / 2> "$typo/stderr"
grep -qF 'typo-link/index.html → /works/typo/' "$typo/stderr"

echo "[SITE-11] ページ内のリンクに対応する id がある（リンク切れの見本で失敗する）"
check_anchors "$pub"
not check_anchors "$typo/public" 2> "$typo/anchors"
grep -qF 'typo-link/index.html → #skils' "$typo/anchors"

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
    { print }' hugo.toml > "$v/hugo.toml"
}
focus focus-3 3 0 && build_variant focus-3
focus focus-8 8 0 && build_variant focus-8
focus focus-2 2 0 && variant_fails focus-2 '経験は 3〜8 項目にします（2 項目）'
focus focus-9 8 0
printf '\n[[params.top.focus]]\n  name = "9 項目目"\n  description = "見本"\n' >> "$v/hugo.toml"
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
  part main "$1" | grep -oE "<a class=${q}work-card$q href=[^>]*>" | hrefs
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
  part main "$f" | has_href /works/
done

echo "[TOP-06] Top の main に /about/ と /works/ へのリンクがある"
has_href /about/ <<< "$top"
has_href /works/ <<< "$top"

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

echo "[TOP-15] 身分証カードの前に拡大のチェックボックス（id=idcard-zoom）があり、それを指すラベル（「拡大する」「閉じる」のボタンと、カードの外の面）がある"
grep -qE "<input class=${q}idcard-zoom-toggle$q type=${q}checkbox$q id=${q}idcard-zoom$q>.*<div class=${q}idcard$q>" <<< "$top"
grep -qE "<label class=${q}idcard-backdrop$q for=${q}idcard-zoom$q aria-hidden=${q}true$q></label>" <<< "$top"
grep -qE "<label class=${q}idcard-zoom$q for=${q}idcard-zoom$q><span[^>]*>拡大する</span><span[^>]*>閉じる</span></label>" <<< "$top"

echo "[TOP-17] 本番の CSS で、カードの文字の大きさ（--fs とその既定値）は 28 以上。経験だけは 25.5（横長のカードでイラストに重ならないため）、QR コードの名前だけは 12 より大きい"
rules=$(tr '}' '\n' < "$pub/$css") # 規則ごとに 1 行（"@media …{" は次の規則の行の頭に付く）
qr_rule='(^|\{)\.idcard-qr>li\{'
qr_fs=$(grep -E "$qr_rule" <<< "$rules" | grep -oE -- '--fs:[0-9.]+' | cut -d: -f2)
test -n "$qr_fs"
awk '$1 <= 12 { bad = 1 } END { exit bad }' <<< "$qr_fs"
narrow_rule='(^|\{)\.focus\{'
test "$(grep -E "(^|\{)\.focus\{" <<< "$rules" | grep -oE -- '--fs:[0-9.]+')" = "--fs:25.5"
card_fs=$(grep -vE "$qr_rule|$narrow_rule" <<< "$rules" | grep -oE -- '--fs:[0-9.]+|var\(--fs,[0-9.]+\)' | grep -oE '[0-9.]+')
test -n "$card_fs"
awk '$1 < 28 { bad = 1 } END { exit bad }' <<< "$card_fs"

echo "[SITE-13] すべてのページのヘッダーに、サイト内の設定のアイランド（端末に保存する）がある"
for f in "${pages[@]}"; do
  part header "$f" | grep -qE "data-elm-island=$q?Islands.Settings$q? data-storage=$q?site-settings"
done

echo "[SITE-15] ヘッダーはスクロールしても画面の上に付いたまま（sticky・top:0・地色・前面）で、ページ内の飛び先はヘッダーの高さだけ下げる"
for d in 'position:sticky' 'top:0' 'z-index:' 'background-color:var\(--site-paper\)'; do
  grep -qE "(^|[}])\.site-header\{[^}]*$d" <<< "$main_css"
done
grep -qE '(^|[}])html\{[^}]*scroll-padding-top:var\(--header-h\)' <<< "$main_css"

echo "[AB-01] About の <h2> が README の節の順で、それぞれに id があり、折りたたまない"
about=$(part main "$pub/about/index.html")
h2=$(grep -oE '<h2 id=[^>]+>[^<]+' <<< "$about" | sed -E 's/.*>//' | tr '\n' ' ')
test "$h2" = "自己紹介 何をしているか 研究 経験 技術スタック 活動の年表 外部リンク "
not grep -qF '<details' <<< "$about"

echo "[AB-02] 自己紹介に所属・分野・関心の語と、G^2 の外部リンクがある"
intro=$(h2_section intro <<< "$about")
for s in 山梨大学 コンピュータ科学 自然言語処理 UI/UXデザイン ゲーム開発 Webインフラ 体験; do
  grep -qF "$s" <<< "$intro"
done
has_href "$(sed -nE '/^ *key *= *"g2"/,/url/ s/^ *url *= *"([^"]+)"$/\1/p' hugo.toml)" <<< "$intro"

echo "[AB-03] 何をしているかに README の 6 項目が、名前を先頭の <strong> にして並ぶ"
whatido=$(h2_section what-i-do <<< "$about" | grep -oE '<li><strong>[^<]+</strong>' | sed -E 's#<li><strong>##; s#</strong>##' | tr '\n' '/')
test "$whatido" = "UI/UX デザイン/イラスト・ビジュアル素材制作/ゲームシステムプログラミング/Web・開発インフラ/文章作品(小説など)/部員の研修・教育/"

echo "[AB-04] 研究の節は、研究の作品があればそのページへリンクし、なければリンクを出さない"
h2_section research <<< "$about" | has_href /works/mt-research/
variant no-research
rm -r "$v/content/works/mt-research"
sed -i '/^work = "mt-research"$/d' "$v/data/timeline.toml"
build_variant no-research
part main "$v/public/about/index.html" | h2_section research | not grep -qF '<a '

echo "[AB-05] 経験に、アルバイトの詳細非公開と、サークルの代表の経験がある"
experience=$(h2_section experience <<< "$about")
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
test "$(h2_section skills <<< "$about" | grep -oF '<li>' | wc -l)" -eq "$(grep -c '^\[\[skills\]\]$' data/skills.toml)"
not grep -rqF 'skillicons' layouts/ data/ "$pub"
not grep -qF '<img' <<< "$(h2_section skills <<< "$about")"

echo "[AB-08] About の外部リンクの節に、置き場所の全 URL がある"
test "$(h2_section links <<< "$about" | hrefs)" = "$social"

echo "[AB-09] 技術の名前が段階をまたいで重複するとビルドが失敗し、名前を示す"
variant skills-dup
printf '\n[[skills]]\nname = "Python"\nlevel = "Experienced"\nfield = "言語"\n' >> "$v/data/skills.toml"
variant_fails skills-dup '技術 Python が重複しています'

echo "[AB-10] 活動の start・end の形が違うか end が start より前ならビルドが失敗する（同じ月は通る：本番の音楽ゲーム）"
variant bad-month
sed -i 's/^start = "2024-10"$/start = "2024-1"/' "$v/data/timeline.toml"
variant_fails bad-month 'start は YYYY-MM の形で書きます'
variant end-before
sed -i 's/^end = "2025-12"$/end = "2025-04"/' "$v/data/timeline.toml"
variant_fails end-before 'end（2025-04）が start（2025-11）より前です'

echo "[AB-11] 活動の work が存在しない作品か下書きの作品を指すとビルドが失敗する"
variant work-typo
sed -i 's/^work = "music-game"$/work = "typo"/' "$v/data/timeline.toml"
variant_fails work-typo 'work（typo）の作品がないか、下書きです'
variant work-draft
cp -r testdata/works/sample-draft "$v/content/works/"
sed -i 's/^work = "music-game"$/work = "sample-draft"/' "$v/data/timeline.toml"
variant_fails work-draft 'work（sample-draft）の作品がないか、下書きです'

echo "[SITE-12][CR-05] すべてのページの <footer> に /credits/ へのリンクがあり、ヘッダーのナビにはない"
for f in "${pages[@]}"; do
  part footer "$f" | has_href /credits/
  part header "$f" | not has_href /credits/
done

credits=$(part main "$pub/credits/index.html")
echo "[CR-01] Credits の <h2> が 3 つの節の順で、それぞれに id がある"
test "$(grep -oE '<h2 id=[a-z]+>[^<]+' <<< "$credits" | sed -E 's/.*>//' | tr '\n' ' ')" = "第三者の配布物とライセンス 外部サービスとプライバシー 作品の利用条件 "

echo "[CR-02] 第三者の配布物の節に Open Props・Phosphor Icons と Noto Sans JP・Noto Serif JP、ライセンス文書へのリンクがあり、文書が配信される"
licenses=$(h2_section licenses <<< "$credits")
for s in 'Open Props' 'Phosphor Icons' 'Noto Sans JP' 'Noto Serif JP'; do
  grep -qF "$s" <<< "$licenses"
done
for l in /vendor/open-props/LICENSE /vendor/phosphor-icons/LICENSE /vendor/noto-sans-jp/OFL.txt /vendor/noto-serif-jp/OFL.txt; do
  has_href "$l" <<< "$licenses"
  test -f "$pub$l"
done

echo "[CR-03] 外部サービスの節に youtube-nocookie.com・calendar.google.com と、新しいタブで開く Google プライバシーポリシーへのリンクがある"
privacy=$(h2_section privacy <<< "$credits")
grep -qF 'youtube-nocookie.com' <<< "$privacy"
grep -qF 'calendar.google.com' <<< "$privacy"
grep -qE "<a href=${q}https://policies.google.com/privacy$q target=${q}_blank$q rel=${q}noopener$q>" <<< "$privacy"

echo "[CR-04] 作品の利用条件の節に空でない文がある"
grep -qE '<p>[^<]+</p>' <<< "$(h2_section terms <<< "$credits")"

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
test "$(grep -oE '<nav aria-label=種類>.*</nav>' <<< "$list" | hrefs)" = "#game #writing "
grep -qF 'まだ作品はありません' "$tmp/works-empty/public/works/index.html"

echo "[WK-03] まとまりの中は制作中を先に、次に終了した作品を end の新しい順に並べる"
test "$(grep -oE '<h2 id=game>.*<h2 id=writing>' <<< "$list" | grep -oE "work-card$q href=[^>]+" | hrefs)" = "/works/sample-image/ /works/sample-emoji/ "
test "$(part main "$tmp/works-featured-date/public/works/index.html" | grep -oE "work-card$q href=[^>]+" | hrefs)" = "/works/ongoing/ /works/ended-new/ /works/ended-old/ "

echo "[WK-04] 種類が一覧にない作品でビルドが失敗する"
works_fails $b/bad-kind 'kind（other）は種類の一覧にありません'

echo "[WK-05] 必須の項目がない作品でビルドが失敗し、同じ欠けのある下書きは通る"
works_fails $b/no-summary 'summary がありません'
# 見本（testdata/works/sample-text）から必須の項目を 1 つずつ消した作品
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
grep -qE '(^|[}])[^{}]*\.work-video[^{}]*\{[^}]*min-width:200px' <<< "$main_css"
grep -qE '(^|[}])[^{}]*\.work-video[^{}]*\{[^}]*min-height:200px' <<< "$main_css"
not grep -qE '\.work-video[^{}]*::?(before|after)' <<< "$main_css"
not grep -qE '(^|[}])[^{}]*\.work-video[^{}]*\{[^}]*(filter|transform|clip|mask|opacity|mix-blend-mode|position):' <<< "$main_css"
# プレーヤーの上に重ねられる要素を作らない。例外は、Top にだけある拡大のチェックボックスがチェックされたときの規則（身分証カードの拡大。TOP-15、ADR-0013）
zoomed='\.idcard-zoom-toggle:checked ~ [^,{]*'
not grep -qE 'position:(absolute|fixed)' <<< "$(tr '}' '\n' <<< "$main_css" | grep -vE "(^|\{)($zoomed,)*$zoomed\{")"

echo "[SC-01] 予定のページに、Google カレンダーの埋め込み（calendar.google.com に固定、ID と時間帯だけ）の iframe が 1 つある"
sched=$(part main "$pub/schedule/index.html")
test "$(grep -oF '<iframe' <<< "$sched" | wc -l)" -eq 1
# 期待する src は hugo.toml の ID から組み立てる（@ と # は URL の中で %40・%23 になる）
cal=$(sed -nE 's/^ *calendar = "(.*)"$/\1/p' hugo.toml)
cal=${cal//@/%40}
cal=${cal//#/%23}
cal=${cal//./\\.}
grep -qE "<iframe src=${q}https://calendar\.google\.com/calendar/embed\?ctz=Asia%2FTokyo&(amp;)?src=$cal$q" <<< "$sched"

echo "[SC-02] iframe は遅延読み込みで title を持ち、幅は枠いっぱい（横にスクロールさせない）、高さの下限は 500px。Referer を消さない"
iframe=$(grep -oE '<iframe [^>]*>' <<< "$sched")
grep -qE "loading=${q}lazy$q" <<< "$iframe"
grep -qE 'title="[^"]+"' <<< "$iframe"
not grep -qF 'referrerpolicy' <<< "$iframe"
grep -qE '\.schedule-frame iframe\{[^}]*width:100%' <<< "$main_css"
not grep -qE 'min-width:500px|overflow-x:auto' <<< "$(grep -oE '\.schedule-frame[^{]*\{[^}]*\}' <<< "$main_css")"
grep -qE '\.schedule-frame iframe\{[^}]*height:max\(500px' <<< "$main_css"

echo "[SC-03] カレンダーの ID でない値（URL など）ではビルドが失敗する"
variant sc-url
sed -i 's#^  calendar = .*#  calendar = "https://evil.example/x"#' "$v/hugo.toml"
variant_fails sc-url 'Google カレンダーの ID'

echo "[SC-04] Credits の外部サービスの節に、Google カレンダーの埋め込み（calendar.google.com）を使うことが書いてある"
grep -qF 'calendar.google.com' <<< "$privacy"
