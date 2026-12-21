# elm/src の import を一覧にし、elm/tests/Generated/Imports.elm を作る（SB-04 が読む。ADR-0002）
cd "$(git rev-parse --show-toplevel)/elm"
out=tests/Generated/Imports.elm
mkdir -p "$(dirname "$out")"

pairs=()
while IFS= read -r file; do
  importer=${file#src/}
  importer=${importer%.elm}
  importer=${importer//\//.}
  while IFS= read -r target; do
    pairs+=("( \"$importer\", \"$target\" )")
  done < <(sed -nE 's/^import[[:space:]]+([A-Za-z0-9_.]+).*/\1/p' "$file")
done < <(find src -name '*.elm' | sort)

{
  echo "module Generated.Imports exposing (all)"
  echo ""
  echo "-- scripts/elm-imports.sh が生成する。手で書き換えない。"
  echo ""
  echo ""
  echo "all : List ( String, String )"
  echo "all ="
  if [ ${#pairs[@]} -eq 0 ]; then
    echo "    []"
  else
    printf '    [ %s\n' "${pairs[0]}"
    for pair in "${pairs[@]:1}"; do printf '    , %s\n' "$pair"; done
    echo "    ]"
  fi
} > "$out"
