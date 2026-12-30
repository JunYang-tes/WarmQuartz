---
name: garmin-connectiq-sdk
description: "Use when working with the Garmin Connect IQ SDK in this repo: locating SDK docs/samples/device definitions, building with monkeyc, running in the simulator with monkeydo, choosing manifest product IDs, or fixing Monkey C strict type-check (-l 3) errors."
---

# Garmin Connect IQ SDK (local toolchain)

This repository is a Connect IQ watch face (`WarmQuartz`, Monkey C). Use this
skill before guessing at SDK paths, compiler flags, device capabilities, or
Monkey C types.

## Local SDK layout

- SDK root: `~/.Garmin/ConnectIQ/Sdks/9.3.1` (detected automatically by `scripts/lib.sh`).
  - `bin/monkeyc` — compiler
  - `bin/simulator` — simulator GUI
  - `bin/monkeydo` — pushes a `.prg` to an already-running simulator
  - `doc/Toybox/<Module>.html`, `doc/Toybox/<Module>/<Class>.html` — API reference
  - `doc/docs/Monkey_C/*.html` — language, types, compiler options
  - `doc/docs/Connect_IQ_FAQ/*.html` — how-tos (watch face second updates, AMOLED, etc.)
  - `doc/docs/Device_Reference/<id>.html` — device reference pages
  - `samples/` — runnable samples (`Analog` is the canonical watch face with
    partial updates, delegate, and settings; `ConfigurableWatchFace`; `AnimationWatchFace`)
  - `bin/templates/watchface/{simple,settings}/` — official watch face scaffolds
    including `properties.xml` / `settings.xml` examples
  - `resources/device-reference/<id>/layout*.svg` — device layout references
- Installed device definitions: `~/.Garmin/ConnectIQ/Devices/<id>/`
  - `compiler.json` — resolution, bitsPerPixel, `appTypes` + `memoryLimit`
  - `simulator.json`, `<id>.api.debug.xml`, `<id>.bin`
  - Currently only `fr255` and `fr255m` are installed. Other device IDs in
    `manifest.xml` produce `Invalid device id found in the application manifest`
    warnings on builds without `-d`; those warnings are expected.
- Device facts (from `compiler.json`):
  - `fr255` / `fr255m`: 260x260 round, 8 bits per pixel (MIP), watch face
    memory limit 131072 bytes.
- Signing key: `developer_key.der` / `.pem` (gitignored; `make build` generates
  them with `openssl` if missing). Never commit them.

## How to look things up instead of guessing

- API details (signatures, nullability, units, constants, API level):
  ```bash
  python3 - <<'PY'
  import re, html
  s = open("$HOME/.Garmin/ConnectIQ/Sdks/9.3.1/doc/Toybox/Weather.html").read()
  t = html.unescape(re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", re.sub(r"<script.*?</script>|<style.*?</style>", "", s, flags=re.S))))
  i = t.find("getCurrentConditions")
  print(t[i:i+1500])
  PY
  ```
- Device capabilities: read `~/.Garmin/ConnectIQ/Devices/<id>/compiler.json`
  (resolution, `appTypes[].memoryLimit`) and the API debug XML for what symbols
  exist on that device.
- Working patterns: copy structure from `samples/Analog/source/*.mc` and
  `bin/templates/watchface/settings/resources/**` rather than inventing resource
  XML syntax.

## Build and run

Prefer the Makefile/scripts, which auto-detect the SDK and key:

```bash
make build                    # type-check build, SDK default target, no -d
make build DEVICE=fr255       # device-targeted build (fr255/fr255m installed)
make build DEVICE=fr255 RELEASE=1
make run DEVICE=fr255         # build + start simulator if needed + monkeydo
make clean
```

- `make build` must end with `BUILD SUCCESSFUL` and exit 0; it uses
  `-l 3 -w` (strict type checking + warnings).
- `DEVICE` is only forwarded as `--device` when it comes from the command line
  or environment (the Makefile's default `DEVICE=fenix7` is intentionally not
  passed to `monkeyc`, so `make build` works without `fenix7` installed).
- Direct invocation:
  ```bash
  ~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/monkeyc -f monkey.jungle -o bin/WarmQuartz.prg \
    -y developer_key.der -l 3 -w [-d fr255] [-r]
  ~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/simulator &
  ~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/monkeydo bin/WarmQuartz.prg fr255
  ```
  `monkeydo` only pushes to an already-running simulator; `scripts/run.sh`
  starts the simulator detached and waits for it. Never add `-d <device>` for a
  device whose definition is not installed just to do a syntax check.
- `monkeyc` needs Java on `PATH`; `-e` packages an IQ file for the store;
  `-r` strips debug info; `-l` levels: 0 off, 1 gradual, 2 informative, 3 strict.

## Monkey C strict typing (`-l 3`) pitfalls

- `Number` and `Float` are distinct. Integer literals and integer arithmetic
  stay `Number`; use `.toFloat()` before float math and `.toNumber()` to
  convert back (e.g. percentage helpers, battery rounding, color blending).
- Nullable values must be checked before use, then cast:
  ```monkeyc
  var info = ActivityMonitor.getInfo();
  var steps = info.steps;
  if (steps != null) {
      return steps as Number;
  }
  ```
- Function parameters/returns should use the exact SDK types (`Graphics.FontType`,
  `Graphics.Dc`, `Gregorian.Info`, `System.ClockTime`, `Numeric`, `Number`).
- `Gregorian.Info.day_of_week` and `.month` are `Number or String` depending on
  format: with `Time.FORMAT_MEDIUM` they are `String`, with `Time.FORMAT_SHORT`
  they are `Number`. Cast explicitly (`as String`, `as Number`).
- Do not route `Graphics.TEXT_JUSTIFY_*` masks through a helper typed as
  `Number`; pass the expression directly to `dc.drawText(..., Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER)`.
  Its signature is `justification as Graphics.TextJustification or Lang.Number`.
- Guard optional APIs with `has`:
  `WatchUi.WatchFace has :onPartialUpdate`, `WatchUi has :WatchFaceDelegate`.
- `fillPolygon` takes `Array<Graphics.Point2D>` where
  `Point2D` is `[Numeric, Numeric]`; coordinates may be `Float` or `Number`.
- Division of two `Number`s yields a `Number`; use `.toFloat()` first when you
  need fractional results.

## Manifest, products, resources

- `manifest.xml`: `type="watchface"`, `entry="WarmQuartzApp"`,
  `minApiLevel="3.2.0"`, `<iq:products>` with `<iq:product id="..."/>`,
  `<iq:permissions/>` empty (watch faces need no permissions), and
  `<iq:languages>` for `zhs` / `zht`.
- Product IDs can be checked against SDK `resources/device-reference/` or
  `doc/docs/Device_Reference/`. Do not remove products because of the expected
  uninstalled-device warnings.
- Resources: English base in `resources/`, translations in `resources-zhs/` and
  `resources-zht/`. Every `@Strings.X` used by `settings.xml` / `manifest.xml`
  must exist in all three `strings.xml` files; every property key must exist in
  `resources/settings/properties.xml`.
