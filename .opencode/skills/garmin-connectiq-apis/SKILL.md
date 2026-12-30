---
name: garmin-connectiq-apis
description: "Use when implementing Connect IQ watch face data widgets or custom drawing: Weather conditions/temperature, ActivityMonitor/Activity steps, calories, stress, heart rate, System battery/clock/device settings, Gregorian date/time, and Graphics.Dc primitives, fonts, polygons, arcs, and clipping."
---

# Connect IQ data and drawing APIs (watch face)

All APIs below were verified against the local Connect IQ 9.3.1 SDK docs
(`~/.Garmin/ConnectIQ/Sdks/9.3.1/doc/Toybox/...`). Fields are often nullable —
always null-check and cast under strict typing (`-l 3`).

## Time and date

- `System.getClockTime()` → `System.ClockTime` with `hour` (0–23), `min`,
  `sec` as `Number`. Use `number.format("%02d")` for zero padding.
- `Time.now()` → `Time.Moment`.
- `Gregorian.info(moment, Time.FORMAT_SHORT)` / `FORMAT_MEDIUM` →
  `Gregorian.Info`:
  - `year`, `day`, `hour`, `min`, `sec` are `Number`.
  - `day_of_week` and `month` are `Number or String`: `FORMAT_SHORT` gives
    numbers (`day_of_week` 1=Sunday…7=Saturday, `month` 1–12),
    `FORMAT_MEDIUM`/`FORMAT_LONG` give device-language strings (e.g. "Sun",
    "Jan"). Cast explicitly: `(info.day_of_week as String)`,
    `(info.month as Number)`.
  - For a compact `MM-DD`, use `Gregorian.info(now, Time.FORMAT_SHORT)` and
    `month.format("%02d") + "-" + day.format("%02d")`.

## Weather

- `Weather.getCurrentConditions()` → `Weather.CurrentConditions or Null`
  (null when no cached data; API 3.2.0+).
- `CurrentConditions` fields (all nullable):
  - `temperature as Numeric or Null` — Celsius.
  - `condition as Number or Null` — one of `Weather.CONDITION_*`.
  - `highTemperature`, `lowTemperature`, `feelsLikeTemperature`,
    `precipitationChance`, `relativeHumidity`, `windSpeed`, `windBearing`,
    `cloudCover`, `uvIndex`, `pressure`, `visibility`, `observationTime`, etc.
- Temperature units: `System.getDeviceSettings().temperatureUnits` is
  `System.UNIT_METRIC` (0, Celsius) or `System.UNIT_STATUTE` (1, Fahrenheit).
  Convert: `f = c * 9.0 / 5.0 + 32.0` (use `.toFloat()` / `.toNumber()` and
  rounding).
- `Weather.CONDITION_*` numeric values (0–53):

  | Value | Constant | Value | Constant |
  |---|---|---|---|
  | 0 | CLEAR | 27 | CHANCE_OF_SHOWERS |
  | 1 | PARTLY_CLOUDY | 28 | CHANCE_OF_THUNDERSTORMS |
  | 2 | MOSTLY_CLOUDY | 29 | MIST |
  | 3 | RAIN | 30 | DUST |
  | 4 | SNOW | 31 | DRIZZLE |
  | 5 | WINDY | 32 | TORNADO |
  | 6 | THUNDERSTORMS | 33 | SMOKE |
  | 7 | WINTRY_MIX | 34 | ICE |
  | 8 | FOG | 35 | SAND |
  | 9 | HAZY | 36 | SQUALL |
  | 10 | HAIL | 37 | SANDSTORM |
  | 11 | SCATTERED_SHOWERS | 38 | VOLCANIC_ASH |
  | 12 | SCATTERED_THUNDERSTORMS | 39 | HAZE |
  | 13 | UNKNOWN_PRECIPITATION | 40 | FAIR |
  | 14 | LIGHT_RAIN | 41 | HURRICANE |
  | 15 | HEAVY_RAIN | 42 | TROPICAL_STORM |
  | 16 | LIGHT_SNOW | 43 | CHANCE_OF_SNOW |
  | 17 | HEAVY_SNOW | 44 | CHANCE_OF_RAIN_SNOW |
  | 18 | LIGHT_RAIN_SNOW | 45 | CLOUDY_CHANCE_OF_RAIN |
  | 19 | HEAVY_RAIN_SNOW | 46 | CLOUDY_CHANCE_OF_SNOW |
  | 20 | CLOUDY | 47 | CLOUDY_CHANCE_OF_RAIN_SNOW |
  | 21 | RAIN_SNOW | 48 | FLURRIES |
  | 22 | PARTLY_CLEAR | 49 | FREEZING_RAIN |
  | 23 | MOSTLY_CLEAR | 50 | SLEET |
  | 24 | LIGHT_SHOWERS | 51 | ICE_SNOW |
  | 25 | SHOWERS | 52 | THIN_CLOUDS |
  | 26 | HEAVY_SHOWERS | 53 | UNKNOWN |

  Group these into a few icon shapes (sunny, partly cloudy, cloudy, rain,
  pouring, snow, storm, fog) rather than drawing 54 icons.

## Activity, heart rate, stress, battery

- `ActivityMonitor.getInfo()` → `ActivityMonitor.Info`; every field may be
  null (`steps`, `stepGoal`, `calories`, `distance` in cm, `floorsClimbed`,
  `activeMinutesDay`, `stressScore`, `respirationRate`, `timeToRecovery`, …).
  - `calories`: total calories burned so far today (kcal).
  - `stressScore`: current stress score (0–100 when valid; treat out-of-range
    or null as unavailable and show `--`).
  - `ActivityMonitor.INVALID_HR_SAMPLE` = 255 (sentinel for invalid samples).
- `Activity.getActivityInfo()` → `Activity.Info`; `currentHeartRate` (bpm,
  nullable) and `calories` (current activity kcal, nullable) are the fields used
  here. Validate heart rate: `hr != null && hr > 0 && hr != ActivityMonitor.INVALID_HR_SAMPLE`.
- `System.getSystemStats()` → `System.Stats`:
  - `battery as Float` (percentage 0–100; round with `(battery + 0.5).toNumber()`),
    plus `charging`, `batteryInDays`, `freeMemory`, `totalMemory`, `usedMemory`.
- `System.getDeviceSettings()` → `System.DeviceSettings`:
  - `is24Hour as Boolean` — follow-watch time format.
  - `temperatureUnits as System.UnitsSystem`.
  - `alarmCount as Number`, `notificationCount as Number` — >0 shows icons.
  - `screenWidth`, `screenHeight`, `screenShape` (`System.SCREEN_SHAPE_ROUND` 1,
    `SCREEN_SHAPE_SEMI_ROUND` 2, `SCREEN_SHAPE_RECTANGLE` 3,
    `SCREEN_SHAPE_SEMI_OCTAGON` 4), `systemLanguage`, `doNotDisturb`, etc.
  - Newer fields may not exist on older devices; guard optional ones with
    `settings has :field`.

## Graphics.Dc primitives

- State: `dc.setColor(fg, bg)` (24-bit `0xRRGGBB` or `Graphics.COLOR_*`;
  `Graphics.COLOR_TRANSPARENT` = -1), `dc.setPenWidth(width)`, `dc.clear()`
  (fills with background color).
- Rectangles/circles/lines:
  - `dc.drawLine(x1, y1, x2, y2)`
  - `dc.drawCircle(cx, cy, r)`, `dc.fillCircle(cx, cy, r)`
  - `dc.drawRectangle(x, y, w, h)`, `dc.fillRectangle(x, y, w, h)`
  - `dc.drawRoundedRectangle(x, y, w, h, radius)`,
    `dc.fillRoundedRectangle(x, y, w, h, radius)`
  - `dc.fillEllipse(cx, cy, rx, ry)`
- Polygon: `dc.fillPolygon(pts as Array<Graphics.Point2D>)`, where
  `Point2D = [Numeric, Numeric]`; up to 64 points. Works with `Float` or
  `Number` coordinates (used for seven-segment digits, icons, flame, etc.).
- Arc: `dc.drawArc(cx, cy, r, direction, degreeStart, degreeEnd)`;
  `Graphics.ARC_CLOCKWISE` (1) or `ARC_COUNTER_CLOCKWISE` (0). Angles:
  0° = 3 o'clock, 90° = 12 o'clock, 180° = 9 o'clock, 270° = 6 o'clock; equal
  start/end draws a full circle. All parameters are truncated toward zero.
- Clipping (API 2.3.0+): `dc.setClip(x, y, w, h)` and `dc.clearClip()`. Use for
  partial updates; pixels in the clip are all considered modified when any pixel
  changes.
- Text:
  - `dc.drawText(x, y, font, text, justification)`; `font` is
    `Graphics.FontType` (`Graphics.FONT_XTINY`=0, `FONT_TINY`=1, `FONT_SMALL`=2,
    `FONT_MEDIUM`=3, `FONT_LARGE`=4, `FONT_NUMBER_MILD`=5, `FONT_NUMBER_MEDIUM`=6,
    `FONT_NUMBER_HOT`=7, `FONT_NUMBER_THAI_HOT`=8, plus `FONT_SYSTEM_*` and
    `FONT_GLANCE`=18).
  - Justification flags: `TEXT_JUSTIFY_RIGHT`=0, `CENTER`=1, `LEFT`=2,
    `VCENTER`=4; combine one horizontal + `VCENTER` with bitwise OR.
  - Measure: `dc.getTextWidthInPixels(text, font)`,
    `dc.getFontHeight(font)`, `dc.getTextDimensions(text, font)`.
  - Built-in fonts are anti-aliased and cannot be drawn into palette-based
    `BufferedBitmap`s; `dc.getWidth()` / `dc.getHeight()` return the drawable
    size.

## Defensive patterns used in this repo

- Return `--` for missing weather/temperature, heart rate, and stress; never
  display raw null or sentinel values (255 for HR).
- Keep calculations in `Number` for layout; convert to `Float` only for
  geometry/unit math and back with `.toNumber()`.
- Clamp percentages (battery 0–100, fill widths) before drawing.
- Use `Weather.getCurrentConditions()` and `ActivityMonitor.getInfo()` at most
  once per redraw where practical, and avoid expensive queries in
  `onPartialUpdate()`.
