# elm/src/Islands/*.elm をまとめて assets/elm/islands.js にコンパイルする（ADR-0002）。
# 引数 --dev のときは最適化しない（Debug を使える）。アイランドがなければ islands.js を消す。
cd "$(git rev-parse --show-toplevel)/elm"
out=../assets/elm/islands.js

mapfile -t islands < <(find src/Islands -maxdepth 1 -name '*.elm' 2>/dev/null | sort)
if [ ${#islands[@]} -eq 0 ]; then
  rm -f "$out"
  exit 0
fi

mkdir -p "$(dirname "$out")"
if [ "${1:-}" = "--dev" ]; then
  elm make "${islands[@]}" --output="$out"
else
  elm make --optimize "${islands[@]}" --output="$out"
fi
