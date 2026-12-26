# CLAUDE.md — ProFiles (SketchUp extension)

- Owner: Yahya — production engineer (HOMAG / woodWOP), **not a programmer**, new to SketchUp. Talk to him in Egyptian Arabic, short, answer first; code and UI text in English.
- Public, free extension on SketchUp Extension Warehouse under his name (developer account approved Dec 2026). No employer / factory name, no factory programs, no client data in this repo.
- Units mm, ±0.1. **No drilling coordinate invented**: Rastex (Hettich) / Minifix (Häfele) values only from the catalogue / data sheet he sends or a confirmed source; anything else is shown as ASSUMED.
- Connectors: Rastex 15 and Minifix 15 only — no Italian J10.
- Extension Warehouse rules: everything inside `module YahyaA::ProFiles`, no globals, model changes in one `start_operation` / `commit_operation`, never crash or slow SketchUp. Ruby must run on SketchUp 2021 (Ruby 2.7) and 2024+ (Ruby 3.2).
- Keep `cutlist.rb` (and future drilling / MPR / G-code writers) pure Ruby with tests in `test/`; SketchUp calls only in `collect.rb` / `main.rb`.
- Rastex 15 / 18 mm (Dec 26, Yaya): cam Ø15 at 34 = Hettich drawing 13957; depth 15 = factory (Yaya chose it over Hettich's 13.4); bolt Ø8 × 34, socket Ø8 × 14.5, rows 69, ≤ 500 = factory. Socket placed on the bolt's real line (no 69 / 70 offset). Minifix: no confirmed depth for 18 yet.
- Hinges (Dec 26): factory legacy values (cup Ø35 × 13 at 21.5, 100 from ends, ≤ 700; plate 2 × Ø5 × 13 at 37, 32 apart), overlay doors marked left / right. Package (`package.rb`) = every file in one folder: xlsx (own zip writer, no gems) / csv / MPR / DXF / G-code (G81, user's tools) / labels / NOTES. Loose shelves (0.4.0, factory camlock rule): shelf Ø15 × 14 at 7 from ends (underside — Yaya Dec 26), rows 69 / 36 under 174; side pins Ø5 × 12 at mid-thickness on the SAME rows (Yaya Dec 26: "same line" — not the factory +1 mm). Skipped by Yaya: SCM / Biesse. Still open: Minifix 18 depth, drawer runner catalogue.
- Before running: `for f in test/test_*.rb; do ruby -Isrc "$f"; done`; package: `./build.sh`. Nothing here can be run inside SketchUp (no Linux build) — say so; Yahya / testers try it in SketchUp.
