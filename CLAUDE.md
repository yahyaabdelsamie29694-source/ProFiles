# CLAUDE.md — ProFiles (SketchUp extension)

- Owner: Yahya — production engineer (HOMAG / woodWOP), **not a programmer**, new to SketchUp. Talk to him in Egyptian Arabic, short, answer first; code and UI text in English.
- Public, free extension on SketchUp Extension Warehouse under his name (developer account approved Dec 2026). No employer / factory name, no factory programs, no client data in this repo.
- Units mm, ±0.1. **No drilling coordinate invented**: Rastex (Hettich) / Minifix (Häfele) values only from the catalogue / data sheet he sends or a confirmed source; anything else is shown as ASSUMED.
- Connectors: Rastex 15 and Minifix 15 only — no Italian J10.
- Extension Warehouse rules: everything inside `module YahyaA::ProFiles`, no globals, model changes in one `start_operation` / `commit_operation`, never crash or slow SketchUp. Ruby must run on SketchUp 2021 (Ruby 2.7) and 2024+ (Ruby 3.2).
- Keep `cutlist.rb` (and future drilling / MPR / G-code writers) pure Ruby with tests in `test/`; SketchUp calls only in `collect.rb` / `main.rb`.
- Before running: `ruby -Isrc test/test_all.rb`; package: `./build.sh`. Nothing here can be run inside SketchUp (no Linux build) — say so; Yahya / testers try it in SketchUp.
