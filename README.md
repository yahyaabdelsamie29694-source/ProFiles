# ProFiles

**Pro**duction **Files** from a SketchUp cabinet model — a free SketchUp extension by Yahya.

> ⚠️ **Beta.** Always verify the first piece on your machine before production.

## What it does (v0.2.0)

| Feature | Status |
|---|---|
| Cut list (CSV): part, L × W × T, qty, material, edge band | ✅ v0.1.0 |
| Rastex 15 drilling, 18 mm boards → woodWOP MPR (one per board) | ✅ v0.2.0 |
| Minifix 15 drilling | ⏳ waiting for confirmed values |
| G-code | ⏳ next |

### Rastex 15 — 18 mm boards

Found automatically wherever the end or edge of one board sits on the face of another (both 17.5–19.5 mm thick; boards under 10 mm — backs — are left out).

| Hole | Where | Size |
|---|---|---|
| Cam housing | face of the joining board, centre 34 from its end | Ø15 × 15 |
| Bolt | end of the joining board, mid-thickness | Ø8 × 34 |
| Socket | face of the other board, on the bolt's line | Ø8 × 14.5 |

- Rows 69 from the joint's edges; one connector in the middle under 160; at most 500 apart.
- Cams go on the inside face (towards the other board's middle).
- Sources: cam Ø15 and 34 from the end — Hettich drilling drawing 13957; depth 15 (Hettich: 13.4), bolt, socket and rows — the author's factory practice.
- One program per board (`<name>_<L>x<W>x<T>.mpr`), `_B` only if both faces are drilled; the board is turned so its cams are on face A. Identical boards share one program. X = length, Y = width, never a mirror image. `ZA` = height above face B.
- No tool list is written: woodWOP picks the drills. `NOTES.txt` lists every joint that was not drilled.
- Boards must stand square to the axes (rotated boards are listed in `NOTES.txt`, not drilled).

Rastex is a trademark of Hettich; Minifix is a trademark of Häfele. ProFiles is not affiliated
with either; it only drills holes compatible with those connectors.

## How to model

- Every board is its own **Group** or **Component** (a box: length, width, thickness).
- Groups that hold other groups (a whole cabinet) are walked into; only the boards are listed.
- Units: millimetres, rounded to 0.1 mm.
- **L** = the longest side, **W** = the next, **T** = the thinnest. Grain is assumed along **L** — check woodgrain boards before cutting.
- Material = the board's material (or its parent's, or the most-used face material).
- Part name = the group's name, or the component's name.

## Use

- **Extensions → ProFiles → Export cut list (CSV)…** — the selected boards, or the whole model if nothing is selected. Identical boards are counted together.
- **Extensions → ProFiles → Export drilling - Rastex 15 (MPR)…** — pick a folder.
- **Right-click a board → ProFiles: Edge band…** — type the banded sides: `L1 L2 W1 W2` (one Undo step).

## Install

1. Download `ProFiles-x.y.z.rbz` from the Releases page.
2. SketchUp → **Extensions → Extension Manager → Install Extension** → pick the file.

Needs SketchUp Pro / Studio 2021 or newer (desktop; the free web version does not run extensions).

## Develop

```bash
for f in test/test_*.rb; do ruby -Isrc "$f"; done   # tests (plain Ruby, SketchUp mocked)
./build.sh                    # -> dist/ProFiles-<version>.rbz
```

Code: `src/ya_profiles.rb` (loader) and `src/ya_profiles/` — `cutlist.rb`, `joints.rb` (joints + Rastex holes),
`mpr.rb` (woodWOP writer) — pure Ruby, tested; `collect.rb` (reads the model), `main.rb` (menus).

---

## بالعربي

إضافة مجانية لـ SketchUp: ترسم الدولاب ← تطلّع قايمة التقطيع + تخريم الراستكس 15 (لوح 18) في ملفات MPR. المينفكس و G-code في النسخ الجاية.
كل لوح لازم يكون Group أو Component لوحده. المقاسات بالمليمتر. جرّب أول قطعة على الماكينة دايمًا.
