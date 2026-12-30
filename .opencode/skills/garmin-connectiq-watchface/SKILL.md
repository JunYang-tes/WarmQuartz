---
name: garmin-connectiq-watchface
description: "Use when building or modifying a Connect IQ watch face: AppBase/WatchFace lifecycle, onUpdate vs onPartialUpdate, power budget and WatchFaceDelegate, low-power/sleep behavior, settings properties.xml/settings.xml, localized strings, or adaptive round/rectangle layout."
---

# Connect IQ watch face architecture

This repo's watch face is `WarmQuartzApp` (`source/WarmQuartzApp.mc`) → `WarmQuartzView`
(`source/WarmQuartzView.mc`, extends `WatchUi.WatchFace`) + optional `WarmQuartzDelegate`
(`source/WarmQuartzDelegate.mc`, extends `WatchUi.WatchFaceDelegate`). Everything is
drawn directly to `dc`; there is no layout XML.

## Entry point and delegate

```monkeyc
class WarmQuartzApp extends Application.AppBase {
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new WarmQuartzView();
        if (WatchUi has :WatchFaceDelegate) {
            return [view, new WarmQuartzDelegate(view)];
        }
        return [view];
    }
    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();   // redraw immediately after settings change
    }
}
```

- `WatchFaceDelegate` exists since API 2.3.0; guard with
  `WatchUi has :WatchFaceDelegate` because older devices in the manifest may not
  have it.
- `WarmQuartzDelegate.onPowerBudgetExceeded(powerInfo as WatchFacePowerInfo)` must
  call the view's `turnPartialUpdatesOff()`; the system then stops calling
  `onPartialUpdate()`.

## Lifecycle and power rules

- `onLayout(dc as Dc)`: called when the layout is first determined (and on
  orientation change). Cache `dc.getWidth()`, `dc.getHeight()`, center, and
  short-side radius here; compute geometry with ratios so round and rectangular
  screens both fit.
- `onShow()`: called when the face becomes visible. Reload settings and layout.
- `onUpdate(dc as Dc)`: full-screen redraw. Called every second in high-power
  mode (briefly after a gesture / returning from an app) and once per minute in
  low-power mode. Always repaint the whole face from current data.
- `onPartialUpdate(dc as Dc)`: called once per second in low-power mode on
  devices that support it (API 2.3+). Strict execution-time and pixel-refresh
  budget:
  - Only run when awake, allowed, and seconds are enabled.
  - Use `dc.setClip(x, y, w, h)` around the small seconds region, repaint the
    background there, draw seconds, then `dc.clearClip()`.
  - Keep the clip tiny; all pixels in the clip count as modified. Complex
    backgrounds should be pre-rendered to a `BufferedBitmap` in `onUpdate()`.
  - Do not call `System.print*` here (no-op on device).
- `onEnterSleep()` / `onExitSleep()`: set `_isAwake` false/true and request a
  redraw. While asleep, do not draw seconds.
- `onHide()`: release resources if any.
- Partial updates must be opt-in for power: in this repo `ShowSeconds` defaults
  to `false`, and seconds are only drawn in `onUpdate` when awake + allowed.
- Check support with `WatchUi.WatchFace has :onPartialUpdate` before enabling
  partial updates.

## Settings and resources

- `resources/settings/properties.xml`: default values (types `number`,
  `boolean`, `string`). Current keys: `TimeFormat` (0 follow watch, 1 24h,
  2 12h), `ShowSeconds`, `ShowStats`, `AccentColor`, `BackgroundColor`.
- `resources/settings/settings.xml`: grouped UI (`<group>`, `<setting>`,
  `<settingConfig type="boolean|list|...">`, `<listEntry value="...">`).
  Values can be `0xRRGGBB` numbers for colors.
- `source/WarmQuartzView.mc` `loadSettings()` reads via
  `Application.Properties.getValue(key)` and checks `instanceof Boolean` /
  `instanceof Number` before casting, falling back to defaults.
- `resources/strings/strings.xml` is the English base; add matching keys to
  `resources-zhs/strings.xml` and `resources-zht/strings.xml` (registered in
  `manifest.xml` under `<iq:languages>`). `settings.xml` references strings as
  `@Strings.X` and properties as `@Properties.X`.
- Settings changes arrive through `AppBase.onSettingsChanged()`; call
  `WatchUi.requestUpdate()`. Geometry that depends on a setting (e.g. hiding the
  stats row) should be recomputed in `onUpdate()`/`loadSettings()` as well as
  `onLayout()`.

## Adaptive layout conventions in this repo

- Derive sizes from `_minDim = min(width, height)` and the panel width using
  integer percentage helpers (`pct(value, percent)`) so no floating point is
  needed in layout math.
- Keep all coordinates inside the screen; for round screens avoid corners by
  centering the panel and using the short side for scale.
- Measure text with `dc.getTextWidthInPixels(text, font)` and pick a smaller
  built-in font when it does not fit (`Graphics.FONT_TINY` → `Graphics.FONT_XTINY`).
- Colors are 24-bit `0xRRGGBB`. The retro LCD palette in this repo: black dial
  `0x000000`, cream LCD `0xEFE2B8`, ink `0x11100C`, ghost segment blended from
  ink into LCD background, low-battery red `0x9B2C1F`.
- Time digits are drawn as custom seven-segment polygons (masks indexed 0–9)
  with ghost (off) segments drawn in a lighter ink; seconds reuse the same
  digit routine at a smaller size.

## Verification checklist

1. `make build` succeeds (`BUILD SUCCESSFUL`, exit 0, `-l 3`).
2. `make build DEVICE=fr255` succeeds.
3. `make run DEVICE=fr255` shows the face in the simulator; check top row
   (weather/calories/date), main time, bottom row (steps/stress/heart rate),
   battery, and no clipping/overflow at 260x260.
4. Toggle `ShowStats` / `ShowSeconds` / `TimeFormat` and confirm layout redraws
   and defaults still respect the power rules (seconds off by default, partial
   update clipped).
