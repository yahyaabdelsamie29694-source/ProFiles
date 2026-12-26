# ProFiles

**Pro**duction **Files** from a SketchUp cabinet model — a free SketchUp extension by Yahya.

> ⚠️ **Beta.** Always verify the first piece on your machine before production.

## What it does (v0.7.0)

**Extensions → ProFiles → Export production files…** → pick a folder, you get:

| File | What |
|---|---|
| `<model> - cut list.xlsx` | sheets **Cut list** (part, L × W × T, qty, material, edge band), **Edge band** (net metres per material), **Hardware** (cams, bolts, sockets, hinges, plates) |
| `<model> - cut list.csv` | the same cut list for any program |
| `MPR/*.mpr` | woodWOP (HOMAG) program per board, `_B` when both faces are drilled |
| `DXF/*.dxf` | the same drilling as a 2D DXF for any CAM (layers below) |
| `GCODE/*.nc` | vertical holes for a 3-axis router (G81) — set your tools first |
| `<model> - labels.html` | one label per board (size, material, edge band, program) — open and print |
| `NOTES.txt` | everything that was NOT drilled, and why |

| Feature | Status |
|---|---|
| Cut list, edge band, hardware (Excel + CSV) | ✅ |
| Rastex 15 drilling, 18 mm boards | ✅ |
| Concealed hinges (doors marked left / right, overlay doors) | ✅ |
| woodWOP MPR · DXF · G-code · labels | ✅ |
| Minifix 15, 18 and 19 mm boards (choose it in the menu) | ✅ v0.6.0 |
| Other thicknesses: Rastex 16 / 22, Minifix 15 / 16 / 23–30 | ✅ v0.7.0 |
| Loose shelves on pins (shelves marked loose) | ✅ v0.4.0 |
| Drawer runners — one runner type (box sides marked) | ✅ v0.5.0 |
| Sockets in boards under 17.5 mm | ⏳ waiting for the depth |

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
- No tool list is written: woodWOP picks the drills.

### Thicknesses

The joining board's thickness picks the housing; the bolt is A from the cam face. The socket board must be 17.5 mm or more (socket Ø8 × 14.5).

| Board | Rastex 15 | Minifix 15 |
|---|---|---|
| 15 | – | 12.0, A 7.5 |
| 16 | 12.7, A 8 (Hettich 73456) | 12.5, A 8 |
| 18 | 15, A 9 (factory) | 13.5, A 9 |
| 19 | 15, A 9.5 (factory) | 14.0, A 9.5 |
| 22 | 15.7, A 11 (Hettich 73458) | – |
| 23–25.9 | – | 16.5, A 11.5 |
| 26–28.9 | – | 18.0, A 13 |
| 29–30 | – | 19.5, A 14.5 |

Minifix values: Häfele UK catalogue ("for wood thickness from"). Rastex: Hettich drilling drawings 71948 / 71952, 18–19 = the author's factory depth.

### Minifix 15 — 18 / 19 mm boards

**Extensions → ProFiles → Connector: Minifix 15** (or back to **Rastex 15**). Same joints, same rows, same bolt and socket; only the housing changes:

| Board | Housing | Centre from the face (A) | From the end (B) |
|---|---|---|---|
| 18 mm | Ø15 × 13.5 | 9 | 34 |
| 19 mm | Ø15 × 14.0 | 9.5 | 34 |

Source: Häfele UK catalogue (Minifix 15 housing without rim, 262.26.034 / .035); bolt Ø8 × 34, socket Ø8 × 14.5, rows 69, ≤ 500 apart = the author's factory practice. Other thicknesses: listed in NOTES.txt, not drilled.

### Hinges

Select a door → right-click **ProFiles → Door: hinges left / right** (as you stand in front of it). The side panel right behind its hinge edge is found by itself.

| Hole | Where | Size |
|---|---|---|
| Cup | back of the door, centre 21.5 from the hinge edge, 100 from the top and bottom, at most 700 apart | Ø35 × 13 |
| Mounting plate | inside face of the side, 37 from its front edge, 2 holes 32 apart around the cup's height | Ø5 × 13 |

Source: the author's factory practice (Blum-style 110°). Check the cup distance against your own hinge and overlay.

### Loose shelves

Select a shelf → right-click **ProFiles → Shelf: loose (on pins)**. It gets no Rastex; it may stand up to 3 mm off the sides.

| Hole | Where | Size |
|---|---|---|
| Support | shelf underside, centre 7 from each end, rows 69 from its front and rear (36 when under 174 deep) | Ø15 × 14 |
| Pin | inside face of each side, at the shelf's mid-thickness, same rows | Ø5 × 12 |

Source: the author's factory practice.

### Drawer runners

Select a drawer box side → right-click **ProFiles → Drawer: box side (runner holes)**. The carcase side next to it (up to 30 mm away) gets the holes.

| Hole | Where | Size |
|---|---|---|
| Runner | inside face of the carcase side, 37 and 261 from its front edge, 22 above the bottom of the box side | Ø5 × 13 |

Source: the author's factory practice — **one runner type**. Longer runners and undermount runners need their own holes: check your runner. Front = the end of the carcase side the drawer box is nearer to.

### DXF layers

`OUTLINE` · `DRILL_V_D<Ø>_T<depth>` (circles) · `DRILL_H_<XP|XM|YP|YM>_D<Ø>_T<depth>_Z<height>` (a line from the edge, as long as the depth). X = length, Y = width, as the MPR.

### G-code

**Extensions → ProFiles → G-code settings…**: tools by diameter (`35=4, 15=1, 8=2, 5=3`), safe Z, R plane, feed, rpm, tool change. X0 Y0 = the board's corner as in its MPR, Z0 = the TOP of the board. Vertical holes only (G81). **Dry run first.** `NOTES.txt` lists every joint that was not drilled.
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
- **Extensions → ProFiles → Export production files…** — pick a folder (everything above).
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

إضافة مجانية لـ SketchUp: ترسم الدولاب ← تطلّع قايمة التقطيع (Excel) والشريط والإكسسوار، وتخريم الراستكس 15 والمفصلات في ملفات MPR و DXF و G-code، والـ labels.
كل لوح لازم يكون Group أو Component لوحده. المقاسات بالمليمتر. جرّب أول قطعة على الماكينة دايمًا.
