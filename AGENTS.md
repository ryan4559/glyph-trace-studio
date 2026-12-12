# Glyph Trace Studio

Guidance for AI coding agents and human contributors working on this
repository.

This static web app uses browser-native ES modules. `index.html` is the
glyph-tracing editor (image → crop → Bézier trace → SVG/OpenSCAD).
`taiwan-plate.html` (台灣車牌鑰匙圈產生器) previews 36 traced glyphs and
generates seven OpenSCAD Customizer models in the browser. The models share
the 2012 glyph package on a 45×89 mm canvas (180×356 px at 4 px/mm).

The app is a JavaScript port of the author's earlier private Python
pipeline (not part of this repository). Its regression fixtures use the
author's traces of the official Taiwan 2012-style glyph specification.
The checked-in fixtures are self-contained and can be deliberately rebuilt
from the tracked `taiwan-glyphs/source/` files.

## Running and testing

On Apple Silicon, run every OpenSCAD CLI command through
`tools/openscad-arm64.sh`, including reviews, `--version`, and `--help`.
Qt can abort at startup if a sandbox blocks `hw.optional.neon`. If the
wrapper reports that check failed, request permission to run the same
command outside the sandbox. If unavailable, report the skipped check.
Do not launch OpenSCAD directly or fall back to Rosetta.

```sh
python3 -m http.server 8765                # serve the repository root at http://localhost:8765/
npm test                                  # run all five Node test scripts
node tools/tests/test_autotrace.mjs        # check both pass and exact counts
node tools/tests/test_taiwan_glyphs.mjs    # canonical source -> fallback -> SVG/SCAD parity
node tools/tests/test_taiwan_plates.mjs    # plate SCAD parity, Customizer options, and string escaping
node tools/tests/test_project_schema.mjs   # project-file import sanitization / round-trip
node tools/tests/test_glyph_contract.mjs   # naming + trace-set contract shared by both pages
node tools/build_taiwan_glyphs.mjs         # regenerate traces, glyph outputs, and example assets
node tools/build_taiwan_plates.mjs         # regenerate plates after trace or plate spec changes
node tools/build_autotrace_fixtures.mjs    # deliberately rebuild fixtures from taiwan-glyphs/source/
```

Serve the pages over HTTP or HTTPS so the browser can load ES modules.
Node 22 matches CI. Run the commands directly using Node's standard library.
CI syntax-checks JavaScript modules, runs `npm test`, and rebuilds the SCAD
files to verify parity with the committed outputs. See `.github/workflows/ci.yml`.

- Run `node --check` on changed JavaScript modules and `npm test` after changes
  to generators, trace processing, project storage, or shared glyph code.
- After UI changes, load the affected pages through a static server and check
  the changed interaction. For a plate download change, click the button and
  check the filename and SCAD contents against the generated file when using
  the bundled glyphs and default header.
- After changing model geometry, render the affected model in OpenSCAD.
  Record source dimensions and visually estimated dimensions in the spec.

## Editor storage

The editor seeds an empty IndexedDB store from the bundle manifest
`project.json` (`app: "glyph-trace-studio-bundle"`). Its `ref`, `sources`, and
`traces` fields point to `taiwan-glyphs/example/reference.png`,
`taiwan-glyphs/example/sources.json`, and `taiwan-glyphs/traces.json`,
respectively. "Reload bundled project" and "New project (clear)" both
require two clicks. Editor downloads provide ZIP and per-glyph exports.

User-exported projects use schema v2 (`app: "img2openscad-glyph-editor"`)
and support multiple reference images. IndexedDB
stores `images` as ordered `{id, name, blob}` records plus `activeImageId`;
each saved crop in `sources` carries its `imageId`. Exported JSON uses
`{id, name, dataUrl}` image records. Import and browser-store startup both
migrate the old v1 single `refImage` shape to one `legacy-ref` record. Keep
the source/image association intact: selecting a saved glyph restores its
image, and any bulk glyph re-render must load each source's own image.

## Layout

- `index.html`, `styles.css`, `app.js` — the single-page editor (crop mode,
  trace mode, previews, export, optional bundle loading, EN/繁中 i18n).
  app.js is UI + orchestration only; the domain logic lives in the pure
  modules below. No plate code here — that all lives in
  taiwan-plate.html/taiwan-plate.js/taiwan-plates.js.
- `project-schema.js` — the project-file format: `APP_ID`, default
  settings, resource caps (image count/bytes, project bytes, charset,
  contours, points), v1 single-image → v2 multi-image migration,
  `parseCharset`, the import sanitizers (`sanitizeImportedProject` — only
  `data:image/` URLs, charset-keyed maps, malformed entries dropped, caps
  reject the file) and `buildProjectPayload` for export. Pure functions;
  tested by test_project_schema.mjs.
- `glyph-contract.js` — the naming + trace-set rules shared by app.js and
  taiwan-plate.js: `charSlug`/`fileBase`/`moduleName`, `savedContours`
  (≥3 nodes), `missingChars`, `completeTraceSet` (all-or-nothing set for
  consumers that dispatch on every char). Tested by test_glyph_contract.mjs.
- `scad-escape.js` — `scadString()` OpenSCAD string-literal escaping.
- `taiwan-plate.html`, `taiwan-plate.js`, and `taiwan-plate.css` handle the glyph
  specimen grid and model downloads. The page creates the buttons from `SPECS`
  and `SPECS_2012` and uses `Plates.DEFAULT_HEADER` for the editable SCAD header.
  It uses the editor's IndexedDB settings and glyphs when every A–Z and 0–9
  trace is saved. Otherwise it uses `taiwan-glyphs/traces.json` with the 45×89 mm
  canvas and `glyph_2012_` prefix. The footer identifies the active source.
- `exporters.js` — SVG/SCAD text generation from Bézier traces + `fmt`
  (round-half-even, matches the original Python byte-for-byte), ZIP writer,
  download helpers.
- `autotrace.js` — the auto-tracer (line/arc decomposition; see
  "Auto-trace" below). DOM-free; its `_internals` export exists for the
  tests only. In the app it runs inside `autotrace-worker.js` (a module
  worker) so large masks can't freeze the UI; app.js falls back to a
  synchronous call when workers are unavailable.
- `taiwan-plates.js` contains the shared `buildPlateScad` generator and the
  plate specs described below.
- `storage.js` — IndexedDB key/value wrapper.
- `taiwan-glyphs/` — independent official-specification 2012 glyph package.
  `source/` holds the canonical cubic-Bézier SVG paths; `traces.json` is the
  browser fallback and common generator input; `output/` contains the 36
  pre-generated `2012_<char>.svg`/`.scad` pairs. Its `example/` subdirectory contains the
  generated 1632×1900 grayscale PNG sheet with 24px gutters and 36 crop boxes used by root
  `project.json`.
- `taiwan-1992/output/` — the three pre-generated 1992-layout plate models.
  They embed `glyph_2012_*` modules and are byte-checked by the plate test.
- `taiwan-2012/output/` contains the four new-style models from `SPECS_2012`,
  including `taiwan 2022 license plate(micro electric two-wheeler).scad`.
  `test_taiwan_plates.mjs` checks the generated files byte for byte.
- `ref/` — the author's local reference assets, **gitignored** (kept out
  for licensing; see README "License & source material"): plate reference
  images plus copies of the published new-style plate models
  (`ref/OpenSCAD/`). A fresh clone does not have this directory and
  nothing needs it to run, build, or test; it only matters for re-cropping
  glyphs and as a reference for the original 2012 bases.
- `tools/tests/` — Node tests + the frozen `fixtures/`. The fixture masks
  are rasterized from `taiwan-glyphs/source/`, the author's
  official-specification 2012 glyph traces, not from the Wikimedia Commons
  1992 reference image. Rebuild
  them only deliberately with `tools/build_autotrace_fixtures.mjs`.

## Taiwan plate models

- `SPECS` contains the 1992 car (320×150 mm, 2-4 or 4-2), normal heavy
  motorcycle (250×140 mm, 3-3, 白牌/綠牌), and large heavy motorcycle
  (260×150 mm, 2-2, 紅牌/黃牌). Keep the four 30×10 mm screw slots on the car
  and the top pair of 30×10 mm slots on each motorcycle. The car's 4-2
  `format` shifts cells 3 and 4 by −15 mm and the dot by +100 mm, based on
  the reference image. The car and normal heavy motorcycle use `region`
  with Noto Sans TC in OpenSCAD `text()` for the region caption.
- `SPECS_2012` contains the 3-4 car (380×160 mm), motorcycle (260×140 mm),
  and large heavy motorcycle (300×150 mm, 紅牌 by default with 黃牌 selectable).
  Keep the large heavy motorcycle download labeled `大型重機` and expose its
  colors in the Customizer. `baseLines2012` preserves the MakerWorld base
  geometry with a raised rim, recessed face, and three plum-blossom marks.
  The side marks are recessed, the center is raised, and each star is part
  of its mark. The screw slots measure 34×14 mm on the car and 34×12 mm on
  the motorcycles. The glyph layouts use the traced typeface.
- The three 3-4 models use the optional `ev` block and `is_ev_text` checkbox
  for a top-center `電動車` caption in regular Noto Sans TC. Keep the tuned
  text height, spacing, and center Y values from the specs. They are
  20/1.7/137 for the car, 17/1.15/118 for the motorcycle, and 18/1.15/127
  for the large heavy motorcycle. The large heavy motorcycle defaults to
  white caption text on its red plate.
- The 2022 micro electric two-wheeler (`微型電動二輪車`) also lives in
  `SPECS_2012`. Its default is green on white at a full size of 220×120 mm,
  with `AB55678` across seven fields and two top slots. The geometry beyond
  the plate width and height is estimated from the Changhua Motor Vehicles
  Office illustration. Its `dotOffset` is omitted so the default layout has
  no fixed separator, while `dotW` and `dotH` size the selectable `-` glyph.
- Every position in every model offers A–Z, 0–9, `-`, and `空` (blank).
  Keep letters and digits selectable in every position,
  regardless of the example registration format.
- Change model geometry in `taiwan-plates.js` and regenerate the SCAD files
  with `node tools/build_taiwan_plates.mjs`. Include the affected generated
  models with the source changes. Keep model descriptions and counts in
  `README.md`, `README.zh-TW.md`, and the download page aligned.

## Trace data format

After editing SVGs in `taiwan-glyphs/source/`, run these commands in order.
The first rebuilds the traces, per-glyph outputs, and example assets. The
second embeds the updated glyphs in all seven plate models.

```sh
node tools/build_taiwan_glyphs.mjs
node tools/build_taiwan_plates.mjs
npm test
```

`taiwan-glyphs/traces.json` maps each character to a `{char, contours}`
record. For example, `traces["A"].char` is `"A"` and
`traces["A"].contours[0][0]` is the first node of its outer contour.
Each contour is an array of `{x, y, inX, inY, outX, outY}` nodes containing
an anchor and two Bézier handles on the 180×356 px canvas.
The first contour is the outline and the remaining contours are holes
(`fill-rule="evenodd"`). The checked-in trace set is mechanically converted
from the SVG path commands in `taiwan-glyphs/source/`, preserving cubic
Bézier control points exactly. OpenSCAD polygons are sampled derived output.

## Auto-trace (autotrace.js)

Historical exact-parity port of the original Python tracer: raw pixel boundary →
resample at 0.5 px → maximal straight runs (TLS + bow test) → axis snap →
gentle chains → short flats dissolve → junctions classify as sharp corner /
concave fillet (FILLET_PULL edge extension) / curve region (two-scale
corner test, axis-extrema splits with hysteresis, Schneider fits with
locked end tangents) → `rounden` blends shoulder handles toward ideal arcs
(UI "Roundness", 0..1, default 0.5; at 0 the result follows the raster
facets too squarely on round letters like B/C). The port replicates
numpy/scipy semantics exactly (gaussian_filter1d truncate=4,
arange/searchsorted, unwrap, gradient, floor-modulo, Python slice
clamping) — keep it that way if you touch it, and re-run the parity test.

Check the summary from `node tools/tests/test_autotrace.mjs` against the
current baseline of `72 passed (72 exact), 0 failed`. For matching contour
and node counts, the test accepts a maximum coordinate error of 0.05 px
and counts a result as exact at or below 1e-6 px. A successful exit can
include non-exact results. Investigate any drop in the exact count.

**Auto-trace overwrites the selected char's editing draft** (all trace
editing happens in per-char drafts; only "Save trace" commits to the
stored trace) — don't save it over a hand-traced glyph unless you mean
to.

## Conventions

- Keep traces faithful to the raster; nudge small spots rather than
  idealize/redraw ("prefer faithful trace over redraw").
- The editing canvas is settings-derived (`svgW/svgH` mm × 4 px/mm); the
  Taiwan package uses 45×89 mm, prefix `2012_`, module prefix
  `glyph_2012_`.
- Keep the frontend dependency-free and use Node's standard library for tests.
- Keep scripts, styles, and assets local and compatible with each page's CSP.
