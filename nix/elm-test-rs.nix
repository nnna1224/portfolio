# elm-test-rs の 3.2.0 以降の未リリースの修正（PR #147「Fix the Deno runtime for Deno 2」）を含む版。
# nixpkgs の 3.0.1 は Deno 2 で動かない（Deno.read が削除された）。修正がリリースされ nixpkgs に入ったら、この上書きは消す（ADR-0003）。
{ lib, rustPlatform, fetchFromGitHub, openssl, pkg-config, stdenv }:

rustPlatform.buildRustPackage {
  pname = "elm-test-rs";
  version = "3.2.0-unstable-2026-10-08";

  src = fetchFromGitHub {
    owner = "mpizenberg";
    repo = "elm-test-rs";
    rev = "96c9612f30706bf2537c9a3b3fd73cfbb4646e59"; # PR #147 のマージコミット
    hash = "sha256-NK39afdYLGepKG6GXfi0DEY56BZMS8Jd6Mc6RSNNfvg=";
  };

  cargoHash = "sha256-BrWN4rXTFHXj5aDvdn55ThSAF+NqMbUg7LnQcrapI0U=";

  nativeBuildInputs = [ pkg-config ];
  buildInputs = lib.optionals (!stdenv.hostPlatform.isDarwin) [ openssl ];

  # テストはネットワークを使うため、サンドボックスでは動かない
  doCheck = false;

  meta = {
    description = "Fast and portable executable to run your Elm tests";
    mainProgram = "elm-test-rs";
    homepage = "https://github.com/mpizenberg/elm-test-rs";
    license = lib.licenses.bsd3;
  };
}
