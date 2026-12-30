import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// WarmQuartz — retro LCD watch face.
//
// The whole face is drawn directly to the device context (no layout XML). A
// cream LCD panel sits in the middle of a black dial, framed by GARMIN and
// SPORTS wordmarks. Time is rendered with custom seven-segment polygons so it
// looks like an old digital watch on every supported screen size.
class WarmQuartzView extends WatchUi.WatchFace {

    // ---------------------------------------------------------------- layout
    private var _width as Number = 0;
    private var _height as Number = 0;
    private var _cx as Number = 0;
    private var _cy as Number = 0;
    private var _minDim as Number = 0;
    private var _radius as Number = 0;

    private var _wordmarkTopY as Number = 0;
    private var _wordmarkBottomY as Number = 0;

    private var _panelX as Number = 0;
    private var _panelY as Number = 0;
    private var _panelW as Number = 0;
    private var _panelH as Number = 0;
    private var _panelRadius as Number = 0;

    private var _topRowY as Number = 0;
    private var _mainRowY as Number = 0;
    private var _bottomRowY as Number = 0;
    private var _topRowH as Number = 0;
    private var _mainRowH as Number = 0;
    private var _bottomRowH as Number = 0;
    private var _colW as Number = 0;

    private var _timeStartX as Number = 0;
    private var _timeY as Number = 0;
    private var _digitW as Number = 0;
    private var _digitH as Number = 0;
    private var _digitT as Number = 0;
    private var _pitch as Number = 0;
    private var _extraGap as Number = 0;

    private var _colonX as Number = 0;
    private var _colonTopY as Number = 0;
    private var _colonBotY as Number = 0;
    private var _colonW as Number = 0;

    private var _secStartX as Number = 0;
    private var _secY as Number = 0;
    private var _secW as Number = 0;
    private var _secH as Number = 0;
    private var _secT as Number = 0;
    private var _secPitch as Number = 0;

    private var _ampmX as Number = 0;
    private var _ampmY as Number = 0;

    private var _batteryX as Number = 0;
    private var _batteryY as Number = 0;
    private var _batteryW as Number = 0;
    private var _batteryH as Number = 0;

    private var _secondsClipX as Number = 0;
    private var _secondsClipY as Number = 0;
    private var _secondsClipW as Number = 0;
    private var _secondsClipH as Number = 0;

    // ----------------------------------------------------------------- state
    private var _isAwake as Boolean = true;
    private var _partialUpdatesAllowed as Boolean = false;

    // Extra-small bitmap font for weekday and AM/PM labels (smaller than FONT_XTINY).
    private var _tinyFont as Graphics.FontType = Graphics.FONT_XTINY;
    private var _tinyFontH as Number = 12;

    // Static layer cache: background, bezel, LCD panel and grid.
    private var _staticBitmap as Graphics.BufferedBitmap? = null;
    private var _staticCacheValid as Boolean = false;
    private var _wordmarkReady as Boolean = false;
    private var _wordmarkTopXs as Array<Number> = [];
    private var _wordmarkBottomXs as Array<Number> = [];

    // Precomputed seven-segment polygons (4 time digits + 2 second digits).
    private var _mainSegments as Array<Array<Graphics.Point2D>> = [];
    private var _secSegments as Array<Array<Graphics.Point2D>> = [];
    private var _digitMasks as Array<Number> = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111];

    // Cached device, date and weather data.
    private var _is24Hour as Boolean = true;
    private var _useFahrenheit as Boolean = false;
    private var _hasAlarm as Boolean = false;
    private var _hasNotification as Boolean = false;
    private var _dateMinuteStamp as Number = -1;
    private var _weekdayText as String = "";
    private var _dateText as String = "";
    private var _weatherText as String = "--";
    private var _weatherKind as Number = 2;
    private var _weatherNextUpdate as Number = 0;

    // -------------------------------------------------------------- settings
    private var _showSeconds as Boolean = false;
    private var _showStats as Boolean = true;
    private var _timeFormat as Number = 0; // 0 = follow watch, 1 = 24h, 2 = 12h
    private var _accentColor as Number = 0x11100C;
    private var _bgColor as Number = 0x000000;

    // Derived colors (recomputed whenever settings change).
    private var _lcdBgColor as Number = 0xEFE2B8;
    private var _inkColor as Number = 0x11100C;
    private var _ghostColor as Number = 0xAAA855;
    private var _ampmInactiveColor as Number = 0xC2B58C;
    private var _wordmarkColor as Number = 0xF5ECD6;
    private var _lowBatteryColor as Number = 0x9B2C1F;

    function initialize() {
        WatchFace.initialize();
        _isAwake = true;
        _partialUpdatesAllowed = (WatchUi.WatchFace has :onPartialUpdate);
        loadSettings();
    }

    // ------------------------------------------------------------- lifecycle

    // Called when the layout is first determined (and on orientation change).
    function onLayout(dc as Dc) as Void {
        _width = dc.getWidth();
        _height = dc.getHeight();
        _cx = _width / 2;
        _cy = _height / 2;
        _minDim = _width < _height ? _width : _height;
        _radius = _minDim / 2;

        _tinyFont = WatchUi.loadResource(Rez.Fonts.Tiny) as WatchUi.FontResource;
        _tinyFontH = dc.getFontHeight(_tinyFont);
        reloadSettings();
        computeWordmarkPositions(dc);
    }

    // Called when the watch face is shown.
    function onShow() as Void {
        reloadSettings();
        _isAwake = true;
    }

    // Called by the app when the user changes a setting, and from onShow/onLayout.
    function reloadSettings() as Void {
        loadSettings();
        computeLayout();
        _weatherNextUpdate = 0;
        // The static bitmap palette and geometry depend on settings, so
        // discard the old buffer and recreate it with the new colors.
        _staticBitmap = null;
        _staticCacheValid = false;
    }

    // Called when the watch enters low-power (sleep) mode.
    function onEnterSleep() as Void {
        _isAwake = false;
        WatchUi.requestUpdate();
    }

    // Called when the watch exits low-power mode.
    function onExitSleep() as Void {
        _isAwake = true;
        WatchUi.requestUpdate();
    }

    // Called by the delegate when the partial-update power budget is exceeded.
    function turnPartialUpdatesOff() as Void {
        _partialUpdatesAllowed = false;
        WatchUi.requestUpdate();
    }

    // --------------------------------------------------------------- settings

    private function loadSettings() as Void {
        _showSeconds = readBool("ShowSeconds", false);
        _showStats = readBool("ShowStats", true);
        _timeFormat = readNumber("TimeFormat", 0);
        _accentColor = readNumber("AccentColor", 0x11100C);
        _bgColor = readNumber("BackgroundColor", 0x000000);

        _inkColor = _accentColor;
        // Keep the unlit segments warm (olive-yellow) rather than neutral
        // grey, which reads as a pasted-on patch on the LCD palette.
        _ghostColor = blendColor(_inkColor, _lcdBgColor, 34);
        _ampmInactiveColor = blendColor(_inkColor, _lcdBgColor, 35);
    }

    private function readBool(key as String, fallback as Boolean) as Boolean {
        var value = Application.Properties.getValue(key);
        if (value instanceof Boolean) {
            return value as Boolean;
        }
        return fallback;
    }

    private function readNumber(key as String, fallback as Number) as Number {
        var value = Application.Properties.getValue(key);
        if (value instanceof Number) {
            return value as Number;
        }
        return fallback;
    }

    // Recomputes all geometry. Kept separate from onLayout so a ShowStats
    // change can resize the LCD panel immediately on the next full redraw.
    private function computeLayout() as Void {
        if (_minDim <= 0) {
            return;
        }

        _wordmarkTopY = _cy - pct(_radius, 71);
        _wordmarkBottomY = _cy + pct(_radius, 71);

        _panelW = pct(_minDim, 88);
        _topRowH = pct(_panelW, 15);
        _mainRowH = pct(_panelW, 30);
        _bottomRowH = pct(_panelW, 14);
        _panelH = _topRowH + _mainRowH + (_showStats ? _bottomRowH : 0);
        _panelX = _cx - _panelW / 2;
        _panelY = _cy - _panelH / 2;
        _panelRadius = pct(_panelW, 3);
        _colW = _panelW / 3;

        _topRowY = _panelY;
        _mainRowY = _panelY + _topRowH;
        _bottomRowY = _mainRowY + _mainRowH;

        // Seven-segment time geometry, derived from the panel scale.
        _digitW = pct(_panelW, 14);
        _digitH = pct(_panelW, 24);
        _digitT = pct(_digitW, 20);
        if (_digitT < 2) {
            _digitT = 2;
        }
        _pitch = pct(_panelW, 18);
        _extraGap = pct(_panelW, 5);
        _timeStartX = _panelX + pct(_panelW, 3);
        _timeY = _mainRowY + pct(_mainRowH, 10);

        _colonW = (_panelW * 25) / 1000;
        if (_colonW < 2) {
            _colonW = 2;
        }
        _colonX = _timeStartX + (3 * _pitch + _digitW + _extraGap) / 2 - _colonW / 2;
        _colonTopY = _mainRowY + pct(_mainRowH, 25);
        _colonBotY = _mainRowY + pct(_mainRowH, 65);

        // Small seconds on the right side of the main row.
        _secW = (_panelW * 52) / 1000;
        _secH = (_panelW * 105) / 1000;
        _secT = (_panelW * 12) / 1000;
        if (_secT < 1) {
            _secT = 1;
        }
        _secPitch = (_panelW * 63) / 1000;
        _secStartX = _panelX + (_panelW * 797) / 1000;
        _secY = _mainRowY + pct(_mainRowH, 8);

        _ampmX = _panelX + _panelW - pct(_panelW, 3);
        _ampmY = _mainRowY + pct(_mainRowH, 6);

        _batteryW = pct(_panelW, 12);
        _batteryH = pct(_panelW, 5);
        if (_batteryH < 4) {
            _batteryH = 4;
        }
        _batteryX = _panelX + pct(_panelW, 81);
        _batteryY = _mainRowY + pct(_mainRowH, 76);

        // Partial-update clip: covers both seconds digits plus a small margin.
        // It stays completely inside the flat cream area of the panel.
        _secondsClipX = _secStartX - 2;
        _secondsClipY = _secY - 2;
        _secondsClipW = _secPitch + _secW + 4;
        _secondsClipH = _secH + 4;

        buildSegmentCache();
    }

    // Precompute all segment polygons once per layout change so drawing a
    // digit is only a handful of fillPolygon calls with no float math or
    // temporary point arrays.
    private function buildSegmentCache() as Void {
        _mainSegments = [];
        var x0 = _timeStartX;
        var x1 = x0 + _pitch;
        var x2 = x1 + _pitch + _extraGap;
        var x3 = x2 + _pitch;
        addDigitSegments(_mainSegments, x0, _timeY, _digitW, _digitH, _digitT);
        addDigitSegments(_mainSegments, x1, _timeY, _digitW, _digitH, _digitT);
        addDigitSegments(_mainSegments, x2, _timeY, _digitW, _digitH, _digitT);
        addDigitSegments(_mainSegments, x3, _timeY, _digitW, _digitH, _digitT);

        _secSegments = [];
        addDigitSegments(_secSegments, _secStartX, _secY, _secW, _secH, _secT);
        addDigitSegments(_secSegments, _secStartX + _secPitch, _secY, _secW, _secH, _secT);
    }

    private function addDigitSegments(
        target as Array<Array<Graphics.Point2D>>,
        x as Number,
        y as Number,
        w as Number,
        h as Number,
        t as Number
    ) as Void {
        for (var segment = 0; segment < 7; segment++) {
            target.add(buildSegmentPolygon(segment, x, y, w, h, t));
        }
    }

    private function buildSegmentPolygon(
        segment as Number,
        x as Number,
        y as Number,
        w as Number,
        h as Number,
        t as Number
    ) as Array<Graphics.Point2D> {
        var wf = w.toFloat();
        var hf = h.toFloat();
        var tf = t.toFloat();
        var g = maxFloat(1.5, tf * 0.14);
        var halfH = hf / 2.0;
        var halfT = tf / 2.0;
        var barSlide = tf * 0.3;
        var sideSlide = tf * 0.22;
        var leftTip = halfT + g;
        var rightTip = wf - halfT - g;
        var topTip = halfT + g;
        var ox = x.toFloat();
        var oy = y.toFloat();

        var pts = [] as Array<Graphics.Point2D>;
        if (segment == 0) {
            // A — top horizontal
            pts.add([ox + leftTip - barSlide, oy + halfT - barSlide]);
            pts.add([ox + tf + g - 2.0 * barSlide, oy]);
            pts.add([ox + wf - tf - g + 2.0 * barSlide, oy]);
            pts.add([ox + rightTip + barSlide, oy + halfT - barSlide]);
            pts.add([ox + wf - tf - g, oy + tf]);
            pts.add([ox + tf + g, oy + tf]);
        } else if (segment == 1) {
            // B — upper right vertical
            pts.add([ox + wf - halfT + sideSlide, oy + topTip - sideSlide]);
            pts.add([ox + wf, oy + tf + g - 2.0 * sideSlide]);
            pts.add([ox + wf, oy + halfH - g - halfT + 2.0 * sideSlide]);
            pts.add([ox + wf - halfT + sideSlide, oy + halfH - g + sideSlide]);
            pts.add([ox + wf - tf, oy + halfH - g - halfT]);
            pts.add([ox + wf - tf, oy + tf + g]);
        } else if (segment == 2) {
            // C — lower right vertical
            pts.add([ox + wf - halfT + sideSlide, oy + halfH + g - sideSlide]);
            pts.add([ox + wf, oy + halfH + g + halfT - 2.0 * sideSlide]);
            pts.add([ox + wf, oy + hf - tf - g + 2.0 * sideSlide]);
            pts.add([ox + wf - halfT + sideSlide, oy + hf - halfT - g + sideSlide]);
            pts.add([ox + wf - tf, oy + hf - tf - g]);
            pts.add([ox + wf - tf, oy + halfH + g + halfT]);
        } else if (segment == 3) {
            // D — bottom horizontal
            pts.add([ox + leftTip - barSlide, oy + hf - halfT + barSlide]);
            pts.add([ox + tf + g, oy + hf - tf]);
            pts.add([ox + wf - tf - g, oy + hf - tf]);
            pts.add([ox + rightTip + barSlide, oy + hf - halfT + barSlide]);
            pts.add([ox + wf - tf - g + 2.0 * barSlide, oy + hf]);
            pts.add([ox + tf + g - 2.0 * barSlide, oy + hf]);
        } else if (segment == 4) {
            // E — lower left vertical
            pts.add([ox + halfT - sideSlide, oy + halfH + g - sideSlide]);
            pts.add([ox + tf, oy + halfH + g + halfT]);
            pts.add([ox + tf, oy + hf - tf - g]);
            pts.add([ox + halfT - sideSlide, oy + hf - halfT - g + sideSlide]);
            pts.add([ox, oy + hf - tf - g + 2.0 * sideSlide]);
            pts.add([ox, oy + halfH + g + halfT - 2.0 * sideSlide]);
        } else if (segment == 5) {
            // F — upper left vertical
            pts.add([ox + halfT - sideSlide, oy + topTip - sideSlide]);
            pts.add([ox + tf, oy + tf + g]);
            pts.add([ox + tf, oy + halfH - g - halfT]);
            pts.add([ox + halfT - sideSlide, oy + halfH - g + sideSlide]);
            pts.add([ox, oy + halfH - g - halfT + 2.0 * sideSlide]);
            pts.add([ox, oy + tf + g - 2.0 * sideSlide]);
        } else {
            // G — middle horizontal
            pts.add([ox + leftTip, oy + halfH]);
            pts.add([ox + tf + g, oy + halfH - halfT]);
            pts.add([ox + wf - tf - g, oy + halfH - halfT]);
            pts.add([ox + rightTip, oy + halfH]);
            pts.add([ox + wf - tf - g, oy + halfH + halfT]);
            pts.add([ox + tf + g, oy + halfH + halfT]);
        }
        return pts;
    }

    // ---------------------------------------------------------------- drawing

    // Draws the static background either from the cached buffer or directly
    // when the device has no graphics memory for an offscreen bitmap.
    private function ensureStaticLayer() as Void {
        if (_staticCacheValid || _width <= 0 || _height <= 0) {
            return;
        }
        if (_staticBitmap == null) {
            _staticBitmap = createStaticBitmap();
        }
        if (_staticBitmap == null) {
            return;
        }
        var bitmap = _staticBitmap as Graphics.BufferedBitmap;
        drawStaticLayer(bitmap.getDc());
        _staticCacheValid = true;
    }

    private function createStaticBitmap() as Graphics.BufferedBitmap? {
        if ((Graphics has :ResourceReference) && (Graphics has :createBufferedBitmap)
            && (Graphics.ResourceReference has :get)) {
            return Graphics.createBufferedBitmap({
                :width => _width,
                :height => _height,
                :palette => [_bgColor, 0x0C0C0B, 0x2F2C25, _lcdBgColor, _inkColor]
            }).get() as Graphics.BufferedBitmap;
        }
        if (Graphics has :BufferedBitmap) {
            return new Graphics.BufferedBitmap({
                :width => _width,
                :height => _height,
                :palette => [_bgColor, 0x0C0C0B, 0x2F2C25, _lcdBgColor, _inkColor]
            });
        }
        return null;
    }

    private function drawStaticLayer(dc as Dc) as Void {
        dc.setColor(_bgColor, _bgColor);
        dc.clear();

        // Dark bezel around the cream LCD panel.
        var bezelPad = maxInt(1, pct(_panelW, 1));
        dc.setColor(0x0C0C0B, 0x0C0C0B);
        dc.fillRoundedRectangle(
            _panelX - bezelPad,
            _panelY - bezelPad,
            _panelW + 2 * bezelPad,
            _panelH + 2 * bezelPad,
            _panelRadius + bezelPad
        );
        dc.setColor(0x2F2C25, 0x0C0C0B);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(
            _panelX - bezelPad,
            _panelY - bezelPad,
            _panelW + 2 * bezelPad,
            _panelH + 2 * bezelPad,
            _panelRadius + bezelPad
        );

        // Cream LCD panel.
        dc.setColor(_lcdBgColor, _lcdBgColor);
        dc.fillRoundedRectangle(_panelX, _panelY, _panelW, _panelH, _panelRadius);
        dc.setColor(_inkColor, _lcdBgColor);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(_panelX, _panelY, _panelW, _panelH, _panelRadius);

        drawPanelGrid(dc);
    }

    // Full redraw: invoked once per minute in low-power mode, and whenever the
    // system requests a repaint.
    function onUpdate(dc as Dc) as Void {
        refreshDeviceSettings();

        ensureStaticLayer();
        if (_staticCacheValid && _staticBitmap != null) {
            dc.drawBitmap(0, 0, _staticBitmap as Graphics.BufferedBitmap);
        } else {
            drawStaticLayer(dc);
        }
        drawWordmarks(dc);

        var clock = System.getClockTime();
        var now = Time.now();
        var nowValue = now.value();
        updateDateCache(now);
        if (nowValue >= _weatherNextUpdate) {
            refreshWeather(nowValue);
        }
        var monitorInfo = ActivityMonitor.getInfo();
        var activityInfo = Activity.getActivityInfo();

        drawWeatherCell(dc);
        drawCaloriesCell(dc, monitorInfo, activityInfo);
        drawDateCell(dc);

        drawTime(dc, clock);
        drawColon(dc);

        if (_showSeconds && _isAwake && _partialUpdatesAllowed) {
            drawSeconds(dc, clock);
        }

        drawAmPm(dc, clock);
        drawBattery(dc, getBatteryPercent());
        drawStatusIcons(dc);

        if (_showStats) {
            drawStepsCell(dc, monitorInfo);
            drawStressCell(dc, monitorInfo);
            drawHeartRateCell(dc, activityInfo);
        }
    }

    // Partial update: called once per second on devices that support it.
    // Only the tiny seconds region is repainted, keeping power use minimal.
    function onPartialUpdate(dc as Dc) as Void {
        if (!_isAwake || !_partialUpdatesAllowed || !_showSeconds) {
            return;
        }

        dc.setClip(_secondsClipX, _secondsClipY, _secondsClipW, _secondsClipH);
        dc.setColor(_lcdBgColor, _lcdBgColor);
        dc.fillRectangle(_secondsClipX, _secondsClipY, _secondsClipW, _secondsClipH);

        var clock = System.getClockTime();
        drawSeconds(dc, clock);
        dc.clearClip();
    }

    // Row and column dividers inside the LCD panel.
    private function drawPanelGrid(dc as Dc) as Void {
        var lineW = pct(_panelW, 1);
        if (lineW < 1) {
            lineW = 1;
        }
        dc.setColor(_inkColor, _lcdBgColor);
        dc.setPenWidth(lineW);

        var left = _panelX + 1;
        var right = _panelX + _panelW - 1;

        dc.drawLine(left, _mainRowY, right, _mainRowY);

        var vx1 = _panelX + _colW;
        var vx2 = _panelX + 2 * _colW;
        dc.drawLine(vx1, _topRowY, vx1, _mainRowY);
        dc.drawLine(vx2, _topRowY, vx2, _mainRowY);

        if (_showStats) {
            dc.drawLine(left, _bottomRowY, right, _bottomRowY);
            dc.drawLine(vx1, _bottomRowY, vx1, _bottomRowY + _bottomRowH);
            dc.drawLine(vx2, _bottomRowY, vx2, _bottomRowY + _bottomRowH);
        }

        dc.setPenWidth(1);
    }

    // --------------------------------------------------------- top row cells

    private function drawWeatherCell(dc as Dc) as Void {
        var colX = _panelX;
        var iconSize = pct(_topRowH, 64);
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + pct(_panelW, 5);
        var iconY = _topRowY + (_topRowH - iconSize) / 2;
        var tempText = _weatherText;

        drawWeatherIcon(dc, _weatherKind, iconX, iconY, iconSize);

        var textX = colX + pct(_colW, 47);
        var maxW = colX + _colW - pct(_colW, 4) - textX;
        var font = fitFont3(dc, tempText, maxW, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            textX,
            _topRowY + pct(_topRowH, 48),
            font,
            tempText,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawCaloriesCell(
        dc as Dc,
        monitorInfo as ActivityMonitor.Info,
        activityInfo as Activity.Info
    ) as Void {
        var colX = _panelX + _colW;
        var iconSize = pct(_panelW, 10);
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + (_panelW * 45) / 1000;
        var iconY = _topRowY + pct(_topRowH, 16);
        drawFlame(dc, iconX, iconY, iconSize);

        var activeText = formatCalories(getActiveCalories(activityInfo));
        var totalText = formatCalories(getTotalCalories(monitorInfo));
        var centerX = _panelX + (_panelW * 538) / 1000;
        var topY = _topRowY + pct(_topRowH, 25);
        var botY = _topRowY + pct(_topRowH, 76);

        dc.setColor(_inkColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            centerX,
            topY,
            Graphics.FONT_XTINY,
            activeText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.drawText(
            centerX,
            botY,
            Graphics.FONT_XTINY,
            totalText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawDateCell(dc as Dc) as Void {
        var colX = _panelX + 2 * _colW;
        var centerX = colX + _colW / 2;
        var topY = _topRowY + pct(_topRowH, 25);
        var botY = _topRowY + pct(_topRowH, 76);

        dc.setColor(_inkColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            centerX,
            topY,
            _tinyFont,
            _weekdayText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.drawText(
            centerX,
            botY,
            Graphics.FONT_XTINY,
            _dateText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // -------------------------------------------------------- bottom row cells

    private function drawStepsCell(dc as Dc, monitorInfo as ActivityMonitor.Info) as Void {
        var colX = _panelX;
        var iconSize = (_panelW * 96) / 1000;
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + pct(_panelW, 1);
        var iconY = _bottomRowY + pct(_bottomRowH, 15);
        drawSteps(dc, iconX, iconY, iconSize, iconSize);

        var text = getStepCount(monitorInfo).toString();
        var textX = colX + (_panelW * 98) / 1000;
        var maxW = colX + _colW - pct(_panelW, 1) - textX;
        var font = fitFont3(dc, text, maxW, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            textX,
            _bottomRowY + _bottomRowH / 2,
            font,
            text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawStressCell(dc as Dc, monitorInfo as ActivityMonitor.Info) as Void {
        var colX = _panelX + _colW;
        var iconSize = (_panelW * 113) / 1000;
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + pct(_panelW, 6);
        var iconY = _bottomRowY + pct(_bottomRowH, 12);
        drawStress(dc, iconX, iconY, iconSize, iconSize);

        var text = getStressText(monitorInfo);
        var textX = colX + (_panelW * 175) / 1000;
        var maxW = colX + _colW - pct(_panelW, 1) - textX;
        var font = fitFont3(dc, text, maxW, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            textX,
            _bottomRowY + _bottomRowH / 2,
            font,
            text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawHeartRateCell(dc as Dc, activityInfo as Activity.Info) as Void {
        var colX = _panelX + 2 * _colW;
        var iconW = (_panelW * 91) / 1000;
        var iconH = (iconW * 36) / 48;
        var iconX = colX + pct(_panelW, 5);
        var iconY = _bottomRowY + pct(_bottomRowH, 23);
        drawHeart(dc, iconX, iconY, iconW, iconH);

        var text = formatHeartRate(activityInfo);
        var textX = colX + (_panelW * 155) / 1000;
        var maxW = colX + _colW - pct(_panelW, 1) - textX;
        var font = fitFont3(dc, text, maxW, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            textX,
            _bottomRowY + _bottomRowH / 2,
            font,
            text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // ------------------------------------------------------------- time digits

    private function drawTime(dc as Dc, clock as System.ClockTime) as Void {
        var hour = clock.hour;
        var minute = clock.min;
        var is24Hour = _is24Hour;

        if (_timeFormat == 2) {
            is24Hour = false;
        } else if (_timeFormat == 1) {
            is24Hour = true;
        }

        var d0 = 0;
        var d1 = 0;
        var d2 = minute / 10;
        var d3 = minute % 10;

        if (is24Hour) {
            d0 = hour / 10;
            d1 = hour % 10;
        } else {
            var hour12 = hour % 12;
            if (hour12 == 0) {
                hour12 = 12;
            }
            if (hour12 >= 10) {
                d0 = hour12 / 10;
            } else {
                d0 = -1;
            }
            d1 = hour12 % 10;
        }

        drawDigit(dc, _mainSegments, 0, d0);
        drawDigit(dc, _mainSegments, 1, d1);
        drawDigit(dc, _mainSegments, 2, d2);
        drawDigit(dc, _mainSegments, 3, d3);
    }

    private function drawColon(dc as Dc) as Void {
        dc.setColor(_inkColor, _lcdBgColor);
        var radius = _colonW / 3;
        if (radius < 1) {
            radius = 1;
        }
        dc.fillRoundedRectangle(_colonX, _colonTopY, _colonW, _colonW, radius);
        dc.fillRoundedRectangle(_colonX, _colonBotY, _colonW, _colonW, radius);
    }

    private function drawSeconds(dc as Dc, clock as System.ClockTime) as Void {
        var sec = clock.sec;
        drawDigit(dc, _secSegments, 0, sec / 10);
        drawDigit(dc, _secSegments, 1, sec % 10);
    }

    private function drawAmPm(dc as Dc, clock as System.ClockTime) as Void {
        var is24Hour = _is24Hour;
        if (_timeFormat == 2) {
            is24Hour = false;
        } else if (_timeFormat == 1) {
            is24Hour = true;
        }
        if (is24Hour) {
            return;
        }

        var isAm = clock.hour < 12;
        var y1 = _ampmY + _tinyFontH / 2;
        var y2 = y1 + _tinyFontH;

        dc.setColor(isAm ? _inkColor : _ampmInactiveColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _ampmX,
            y1,
            _tinyFont,
            "AM",
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.setColor(isAm ? _ampmInactiveColor : _inkColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _ampmX,
            y2,
            _tinyFont,
            "PM",
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // Draws one seven-segment digit (or nothing for digit < 0).
    private function drawDigit(
        dc as Dc,
        segments as Array<Array<Graphics.Point2D>>,
        slot as Number,
        digit as Number
    ) as Void {
        if (digit < 0 || digit > 9) {
            return;
        }

        var mask = _digitMasks[digit] as Number;
        var base = slot * 7;

        // Draw unlit segments first, then lit ones, so each digit only needs
        // two color changes instead of one per segment.
        dc.setColor(_ghostColor, _lcdBgColor);
        for (var segment = 0; segment < 7; segment++) {
            if ((mask & (1 << segment)) == 0) {
                dc.fillPolygon(segments[base + segment]);
            }
        }
        dc.setColor(_inkColor, _lcdBgColor);
        for (var segment = 0; segment < 7; segment++) {
            if ((mask & (1 << segment)) != 0) {
                dc.fillPolygon(segments[base + segment]);
            }
        }
    }

    // ---------------------------------------------------------- status widgets

    private function drawBattery(dc as Dc, percent as Number) as Void {
        var x = _batteryX;
        var y = _batteryY;
        var w = _batteryW;
        var h = _batteryH;
        var nubW = pct(w, 9);
        if (nubW < 2) {
            nubW = 2;
        }
        var gap = 1;
        var bodyW = w - nubW - gap;
        var pen = pct(h, 18);
        if (pen < 1) {
            pen = 1;
        }
        var color = percent <= 20 ? _lowBatteryColor : _inkColor;

        dc.setColor(color, _lcdBgColor);
        dc.setPenWidth(pen);
        dc.drawRoundedRectangle(x, y, bodyW, h, maxInt(1, pct(h, 20)));

        var nubH = pct(h, 45);
        if (nubH < 2) {
            nubH = 2;
        }
        dc.fillRectangle(x + bodyW + gap, y + (h - nubH) / 2, nubW, nubH);

        var innerX = x + pen + 1;
        var innerY = y + pen + 1;
        var innerW = bodyW - 2 * (pen + 1);
        var innerH = h - 2 * (pen + 1);
        if (innerW > 0 && innerH > 0 && percent > 0) {
            var fillW = (innerW * percent / 100).toNumber();
            if (fillW < 1) {
                fillW = 1;
            }
            if (fillW > innerW) {
                fillW = innerW;
            }
            dc.fillRectangle(innerX, innerY, fillW, innerH);
        }
        dc.setPenWidth(1);
    }

    private function drawStatusIcons(dc as Dc) as Void {
        var iconSize = pct(_panelW, 6);
        if (iconSize < 8) {
            iconSize = 8;
        }
        var iconY = _mainRowY + pct(_mainRowH, 50);

        var alarmColor = _hasAlarm ? _inkColor : _ghostColor;
        var messageColor = _hasNotification ? _inkColor : _ghostColor;
        drawAlarm(dc, _panelX + pct(_panelW, 80), iconY, iconSize, iconSize, alarmColor);
        drawEmail(dc, _panelX + (_panelW * 873) / 1000, iconY, iconSize, iconSize, messageColor);
    }

    // -------------------------------------------------------------- icon art

    // Renders a contour list from WarmQuartzIcons. Contours flagged 1 are
    // filled with the ink color; contours flagged 0 punch holes with the LCD
    // background color.
    private function drawIcon(
        dc as Dc,
        contours as Array<Array<Number>>,
        x as Number,
        y as Number,
        w as Number,
        h as Number,
        color as Number
    ) as Void {
        for (var c = 0; c < contours.size(); c++) {
            var contour = contours[c] as Array<Number>;
            var fill = contour[0] as Number;
            var pts = [] as Array<Graphics.Point2D>;
            var i = 1;
            while (i + 1 < contour.size()) {
                pts.add([
                    x + (contour[i] as Number) * w / 1000,
                    y + (contour[i + 1] as Number) * h / 1000
                ]);
                i += 2;
            }
            if (pts.size() >= 3) {
                dc.setColor(fill == 1 ? color : _lcdBgColor, _lcdBgColor);
                dc.fillPolygon(pts);
            }
        }
        dc.setColor(color, _lcdBgColor);
    }

    private function drawWeatherIcon(dc as Dc, kind as Number, x as Number, y as Number, s as Number) as Void {
        if (kind == 0) {
            drawWeatherSunny(dc, x, y, s, s);
        } else if (kind == 1) {
            drawWeatherPartly(dc, x, y, s, s);
        } else if (kind == 3) {
            drawWeatherRainy(dc, x, y, s, s);
        } else if (kind == 4 || kind == 6) {
            drawWeatherPouring(dc, x, y, s, s);
        } else if (kind == 5) {
            drawWeatherSnow(dc, x, y, s, s);
        } else {
            drawWeatherCloudy(dc, x, y, s, s);
        }
    }

    private function drawWeatherSunny(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.weatherSunny(), x, y, w, h, _inkColor);
    }

    private function drawWeatherPartly(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.weatherPartly(), x, y, w, h, _inkColor);
    }

    private function drawWeatherCloudy(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.weatherCloudy(), x, y, w, h, _inkColor);
    }

    private function drawWeatherRainy(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.weatherRainy(), x, y, w, h, _inkColor);
    }

    private function drawWeatherPouring(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.weatherPouring(), x, y, w, h, _inkColor);
    }

    private function drawWeatherSnow(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.weatherSnow(), x, y, w, h, _inkColor);
    }

    private function drawFlame(dc as Dc, x as Number, y as Number, s as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.flame(), x, y, s, s, _inkColor);
    }

    private function drawSteps(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.steps(), x, y, w, h, _inkColor);
    }

    private function drawStress(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.stress(), x, y, w, h, _inkColor);
    }

    private function drawHeart(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.heart(), x, y, w, h, _inkColor);
    }

    private function drawAlarm(dc as Dc, x as Number, y as Number, w as Number, h as Number, color as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.alarm(), x, y, w, h, color);
    }

    private function drawEmail(dc as Dc, x as Number, y as Number, w as Number, h as Number, color as Number) as Void {
        drawIcon(dc, WarmQuartzIcons.email(), x, y, w, h, color);
    }

    // ------------------------------------------------------------- wordmarks

    // Wordmark positions depend only on layout/font, so measure them once in
    // onLayout instead of measuring every character on every update.
    private function computeWordmarkPositions(dc as Dc) as Void {
        _wordmarkTopXs = layoutSpacedText(dc, _cx, Graphics.FONT_SMALL, "GARMIN");
        _wordmarkBottomXs = layoutSpacedText(dc, _cx, Graphics.FONT_SMALL, "SPORTS");
        _wordmarkReady = true;
    }

    private function layoutSpacedText(
        dc as Dc,
        centerX as Number,
        font as Graphics.FontType,
        text as String
    ) as Array<Number> {
        var spacing = maxInt(1, pct(_minDim, 1));
        var widths = [] as Array<Number>;
        var total = 0;
        var count = text.length();
        for (var i = 0; i < count; i++) {
            var ch = text.substring(i, i + 1) as String;
            var chWidth = dc.getTextWidthInPixels(ch, font);
            widths.add(chWidth);
            total += chWidth + spacing;
        }
        total -= spacing;

        var xs = [] as Array<Number>;
        var x = centerX - total / 2;
        for (var i = 0; i < count; i++) {
            xs.add(x);
            x += (widths[i] as Number) + spacing;
        }
        return xs;
    }

    private function drawWordmarks(dc as Dc) as Void {
        if (!_wordmarkReady) {
            computeWordmarkPositions(dc);
        }
        drawSpacedWordmark(dc, _wordmarkTopXs, _wordmarkTopY, "GARMIN");
        drawSpacedWordmark(dc, _wordmarkBottomXs, _wordmarkBottomY, "SPORTS");
    }

    private function drawSpacedWordmark(
        dc as Dc,
        xs as Array<Number>,
        centerY as Number,
        text as String
    ) as Void {
        dc.setColor(_wordmarkColor, Graphics.COLOR_TRANSPARENT);
        var count = text.length();
        for (var i = 0; i < count; i++) {
            dc.drawText(
                xs[i] as Number,
                centerY,
                Graphics.FONT_SMALL,
                text.substring(i, i + 1) as String,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }

    // ------------------------------------------------------------------ data

    private function refreshDeviceSettings() as Void {
        var settings = System.getDeviceSettings();
        _is24Hour = settings.is24Hour;
        _useFahrenheit = settings.temperatureUnits == System.UNIT_STATUTE;
        _hasAlarm = settings.alarmCount > 0;
        _hasNotification = settings.notificationCount > 0;
    }

    private function updateDateCache(now as Time.Moment) as Void {
        var minuteStamp = now.value() / 60;
        if (minuteStamp == _dateMinuteStamp) {
            return;
        }
        _dateMinuteStamp = minuteStamp;

        var weekdayInfo = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var dateInfo = Gregorian.info(now, Time.FORMAT_SHORT);
        _weekdayText = (weekdayInfo.day_of_week as String).toUpper();
        var month = dateInfo.month as Number;
        var day = dateInfo.day as Number;
        _dateText = month.format("%02d") + "-" + day.format("%02d");
    }

    private function refreshWeather(nowValue as Number) as Void {
        _weatherText = "--";
        _weatherKind = 2;

        var conditions = Weather.getCurrentConditions();
        if (conditions != null) {
            var tempValue = conditions.temperature;
            if (tempValue != null) {
                var temp = (tempValue as Numeric).toFloat();
                if (_useFahrenheit) {
                    temp = temp * 9.0 / 5.0 + 32.0;
                }
                _weatherText = roundFloat(temp).toString() + "°";
            }
            var conditionValue = conditions.condition;
            if (conditionValue != null) {
                _weatherKind = weatherKind(conditionValue as Number);
            }
        }
        _weatherNextUpdate = nowValue + 60;
    }

    private function getStepCount(info as ActivityMonitor.Info) as Number {
        var steps = info.steps;
        if (steps != null) {
            return steps as Number;
        }
        return 0;
    }

    private function getTotalCalories(info as ActivityMonitor.Info) as Number {
        var calories = info.calories;
        if (calories != null) {
            return calories as Number;
        }
        return 0;
    }

    private function getActiveCalories(info as Activity.Info) as Number {
        var calories = info.calories;
        if (calories != null) {
            return calories as Number;
        }
        return 0;
    }

    private function formatCalories(value as Number) as String {
        if (value >= 100000) {
            return (value / 1000).toNumber().toString() + "k";
        }
        return value.toString();
    }

    private function getStressText(info as ActivityMonitor.Info) as String {
        var stress = info.stressScore;
        if (stress != null) {
            var value = stress as Number;
            if (value >= 0 && value <= 100) {
                return value.toString();
            }
        }
        return "--";
    }

    private function formatHeartRate(info as Activity.Info) as String {
        var heartRate = info.currentHeartRate;
        if (heartRate != null) {
            var value = heartRate as Number;
            if (value > 0 && value != ActivityMonitor.INVALID_HR_SAMPLE) {
                return value.toString();
            }
        }
        return "--";
    }

    private function getBatteryPercent() as Number {
        var battery = (System.getSystemStats().battery + 0.5).toNumber();
        if (battery < 0) {
            battery = 0;
        }
        if (battery > 100) {
            battery = 100;
        }
        return battery;
    }

    // Maps a Weather.CONDITION_* number to one of our icon shapes.
    private function weatherKind(condition as Number) as Number {
        // 0 sunny, 1 partly cloudy, 2 cloudy, 3 rain, 4 pouring,
        // 5 snow, 6 storm, 7 fog/haze
        if (condition == 0 || condition == 22 || condition == 23 || condition == 40) {
            return 0;
        }
        if (condition == 1 || condition == 27 || condition == 43 || condition == 44
            || condition == 45 || condition == 46 || condition == 47 || condition == 52) {
            return 1;
        }
        if (condition == 6 || condition == 12 || condition == 28 || condition == 32
            || condition == 41 || condition == 42) {
            return 6;
        }
        if (condition == 10 || condition == 15 || condition == 26) {
            return 4;
        }
        if (condition == 3 || condition == 11 || condition == 13 || condition == 14
            || condition == 21 || condition == 24 || condition == 25 || condition == 31
            || condition == 49 || condition == 50) {
            return 3;
        }
        if (condition == 4 || condition == 16 || condition == 17 || condition == 18
            || condition == 19 || condition == 48 || condition == 51) {
            return 5;
        }
        if (condition == 8 || condition == 9 || condition == 29 || condition == 30
            || condition == 33 || condition == 34 || condition == 35 || condition == 36
            || condition == 37 || condition == 38 || condition == 39) {
            return 7;
        }
        return 2;
    }

    // --------------------------------------------------------------- helpers

    // Integer percentage of a value (rounded toward zero).
    private function pct(value as Number, percent as Number) as Number {
        return ((value * percent) / 100).toNumber();
    }

    private function maxInt(a as Number, b as Number) as Number {
        return a > b ? a : b;
    }

    private function maxFloat(a as Float, b as Float) as Float {
        return a > b ? a : b;
    }

    private function roundFloat(value as Float) as Number {
        if (value >= 0.0) {
            return (value + 0.5).toNumber();
        }
        return (value - 0.5).toNumber();
    }

    private function fitFont(
        dc as Dc,
        text as String,
        maxWidth as Number,
        preferred as Graphics.FontType,
        fallback as Graphics.FontType
    ) as Graphics.FontType {
        if (dc.getTextWidthInPixels(text, preferred) <= maxWidth) {
            return preferred;
        }
        return fallback;
    }

    private function fitFont3(
        dc as Dc,
        text as String,
        maxWidth as Number,
        preferred as Graphics.FontType,
        fallback as Graphics.FontType,
        lastResort as Graphics.FontType
    ) as Graphics.FontType {
        if (dc.getTextWidthInPixels(text, preferred) <= maxWidth) {
            return preferred;
        }
        if (dc.getTextWidthInPixels(text, fallback) <= maxWidth) {
            return fallback;
        }
        return lastResort;
    }

    // Blend fg into bg: fgPercent = 0 gives bg, 100 gives fg.
    private function blendColor(fg as Number, bg as Number, fgPercent as Number) as Number {
        var fgR = (fg >> 16) & 0xFF;
        var fgG = (fg >> 8) & 0xFF;
        var fgB = fg & 0xFF;
        var bgR = (bg >> 16) & 0xFF;
        var bgG = (bg >> 8) & 0xFF;
        var bgB = bg & 0xFF;

        var r = ((fgR * fgPercent) + (bgR * (100 - fgPercent))) / 100;
        var g = ((fgG * fgPercent) + (bgG * (100 - fgPercent))) / 100;
        var b = ((fgB * fgPercent) + (bgB * (100 - fgPercent))) / 100;

        return ((r.toNumber() << 16) | (g.toNumber() << 8) | b.toNumber());
    }
}
