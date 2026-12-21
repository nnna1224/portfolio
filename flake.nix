{
  description = "Portfolio";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      perSystem = pkgs:
        let
          # Node.js と npm は使わない（ADR-0001、ADR-0003）
          tools = [
            pkgs.hugo
            pkgs.elmPackages.elm
            pkgs.elmPackages.elm-format
            (pkgs.callPackage ./nix/elm-test-rs.nix { })
            pkgs.deno # elm-test-rs がテストを実行する（--deno）
            pkgs.watchexec # dev で Elm の変更を監視する
            pkgs.biome # CSS・JS・JSON の整形と lint
            pkgs.git
            pkgs.coreutils
            pkgs.findutils
            pkgs.gnugrep
            pkgs.gnused
          ];

          # コマンドは shellcheck 済みのスクリプトとして生成する
          command = name: description: text:
            pkgs.writeShellApplication {
              inherit name text;
              runtimeInputs = tools ++ internal;
              meta.description = description;
            };

          # 利用者が直接は使わない部品（中身は scripts/ にある）
          script = name: pkgs.writeShellApplication {
            inherit name;
            runtimeInputs = tools;
            text = builtins.readFile ./scripts/${name}.sh;
          };
          internal = map script [ "elm-imports" "elm-islands" "check-vendor" "check-site" ];

          root = ''cd "$(git rev-parse --show-toplevel)"'';

          commands = rec {
            dev = command "dev" "開発サーバー（http://localhost:1313、自動リロード）" ''
              ${root}
              elm-islands --dev
              watchexec --watch elm/src --exts elm --postpone --quiet -- elm-islands --dev &
              watcher=$!
              trap 'kill "$watcher"' EXIT
              hugo server --bind 127.0.0.1 --port 1313 "$@"
            '';

            build = command "build" "本番ビルド（public/）" ''
              ${root}
              elm-islands
              hugo build --gc --minify --cleanDestinationDir --panicOnWarning
            '';

            # bash の組み込みの test と衝突しないよう tests にする
            tests = command "tests" "Elm のテスト（Deno で実行）" ''
              elm-imports
              ${root}/elm
              elm-format --yes tests/Generated > /dev/null
              elm-test-rs --deno "$@"
            '';

            fmt = command "fmt" "整形と lint の自動修正" ''
              ${root}
              mapfile -t elmFiles < <(find elm/src elm/tests -name '*.elm' -not -path '*/Generated/*')
              elm-format --yes "''${elmFiles[@]}"
              biome check --write .
            '';

            check = command "check" "CI 相当の一括確認（第三者の配布物・整形・lint・テスト・ビルド）" ''
              ${root}
              check-vendor
              biome ci .
              mapfile -t elmFiles < <(find elm/src elm/tests -name '*.elm' -not -path '*/Generated/*')
              elm-format --validate "''${elmFiles[@]}"
              ${tests}/bin/tests
              ${build}/bin/build
              check-site
            '';
          };

          help = pkgs.writeShellApplication {
            name = "help";
            text = ''
              cat <<'TXT'
              dev    開発サーバー（http://localhost:1313、自動リロード）
              build  本番ビルド（public/）
              tests  Elm のテスト（Deno で実行）
              fmt    整形と lint の自動修正
              check  第三者の配布物・整形・lint・テスト・ビルドの一括確認
              TXT
            '';
          };

          asApp = drv: { type = "app"; program = "${drv}/bin/${drv.name}"; };
        in
        {
          apps = builtins.mapAttrs (_: asApp) commands // { default = asApp commands.dev; };

          devShell = pkgs.mkShell {
            packages = tools ++ builtins.attrValues commands ++ [ help ];
          };
        };
    in
    {
      # nix run .#<command>（引数なしの nix run は dev）
      apps = forAllSystems (pkgs: (perSystem pkgs).apps);

      # nix develop（または direnv）で dev / build / tests / fmt / check / help が使える
      devShells = forAllSystems (pkgs: { default = (perSystem pkgs).devShell; });

      formatter = forAllSystems (pkgs: pkgs.nixpkgs-fmt);
    };
}
