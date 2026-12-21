# エージェント向け作業ルール

- 環境は `nix develop` で用意する。ツールを個別にインストールしない。**Node.js と npm は使わない**（ADR-0001、ADR-0003）。
- 変更後は必ず `check`（または `nix run .#check`）を通す。テストだけなら `tests`（bash の組み込みの `test` と区別するため複数形）。
- 仕様は `docs/spec/*.adoc`、設計判断は `docs/adr/*.adoc` に記録する。
- テスト名・検査の見出しには要件 ID（例：`[SB-01]`）を付け、仕様書のトレーサビリティ表と対応させる。
- ページは Hugo（`content/`・`layouts/`）、状態を持つ部分は Elm のアイランド（`elm/src/Islands/`）で作る。
- Elm の機能は `elm/src/Features/<Slice>/` に分け、スライスの外からは `Features.<Slice>` だけを import する。スライス同士は import しない（`[SB-04]` が検査する。ADR-0002）。
- 第三者の CSS・フォントなどは `vendor/<name>/` に無改変で置き、`vendor/SHA256SUMS` とライセンス文書を揃える（ADR-0004、手順は `docs/how-to/add-vendored-library.md`）。第三者の JS は ADR で判断するまで入れない。
- 演出はまず CSS で書く（ADR-0006）。

## 採用する原則
- requirements: REQ-IM, REQ-SM, REQ-EM, REQ-BDD, REQ-ST, REQ-DM
- architecture: ARC-MM, ARC-MS, ARC-HC, ARC-VS, ARC-SOLID, ARC-C4, ARC-ADR, ARC-RFC（主は ARC-MM。ARC-MS は将来、別にデプロイする単位を分けるときだけ使う）
- coding: COD-FP, COD-PROC, COD-FCIS, COD-TDD, COD-MIS, COD-ROP, COD-IH, COD-FL
- testing: TST-PBT, TST-RT, TST-QAS
- docs: DOC-DAC, DOC-FMT, DOC-DIA, DOC-SSOT, DOC-ADR, DOC-RFC, DOC-C4, DOC-MMD
