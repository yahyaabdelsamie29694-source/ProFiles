# ProFiles

**Pro**duction **Files** from a SketchUp cabinet model — a free SketchUp extension by Yahya.

> ⚠️ **Beta.** Always verify the first piece on your machine before production.

## What it does (v0.1.0)

| Feature | Status |
|---|---|
| Cut list (CSV): part, L × W × T, qty, material, edge band | ✅ v0.1.0 |
| Drilling for Rastex / Minifix-type connectors | ⏳ waiting for the hardware catalogue values |
| woodWOP MPR files (one per board) | ⏳ next |
| G-code | ⏳ next |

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
- **Right-click a board → ProFiles: Edge band…** — type the banded sides: `L1 L2 W1 W2` (one Undo step).

## Install

1. Download `ProFiles-x.y.z.rbz` from the Releases page.
2. SketchUp → **Extensions → Extension Manager → Install Extension** → pick the file.

Needs SketchUp Pro / Studio 2021 or newer (desktop; the free web version does not run extensions).

## Develop

```bash
ruby -Isrc test/test_all.rb   # tests (plain Ruby, SketchUp mocked)
./build.sh                    # -> dist/ProFiles-<version>.rbz
```

Code: `src/ya_profiles.rb` (loader) and `src/ya_profiles/` — `cutlist.rb` (pure Ruby, tested),
`collect.rb` (reads the model), `main.rb` (menus).

---

## بالعربي

إضافة مجانية لـ SketchUp: ترسم الدولاب ← تطلّع قايمة التقطيع (والتخريم وملفات MPR و G-code في النسخ الجاية).
كل لوح لازم يكون Group أو Component لوحده. المقاسات بالمليمتر. جرّب أول قطعة على الماكينة دايمًا.
