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

    // -------------------------------------------------------------- settings
    private var _showSeconds as Boolean = false;
    private var _showStats as Boolean = true;
    private var _timeFormat as Number = 0; // 0 = follow watch, 1 = 24h, 2 = 12h
    private var _accentColor as Number = 0x11100C;
    private var _bgColor as Number = 0x000000;

    // Derived colors (recomputed whenever settings change).
    private var _lcdBgColor as Number = 0xEFE2B8;
    private var _inkColor as Number = 0x11100C;
    private var _ghostColor as Number = 0xD3C7A0;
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

        loadSettings();
        computeLayout();
    }

    // Called when the watch face is shown.
    function onShow() as Void {
        loadSettings();
        computeLayout();
        _isAwake = true;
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
        _ghostColor = blendColor(_inkColor, _lcdBgColor, 14);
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
        _panelRadius = pct(_panelW, 5);
        _colW = _panelW / 3;

        _topRowY = _panelY;
        _mainRowY = _panelY + _topRowH;
        _bottomRowY = _mainRowY + _mainRowH;

        // Seven-segment time geometry, derived from the panel scale.
        _digitW = pct(_panelW, 13);
        _digitH = pct(_panelW, 24);
        _digitT = pct(_digitW, 20);
        if (_digitT < 2) {
            _digitT = 2;
        }
        _pitch = pct(_panelW, 17);
        _extraGap = pct(_panelW, 5);
        _timeStartX = _panelX + pct(_panelW, 3);
        _timeY = _mainRowY + pct(_mainRowH, 10);

        _colonW = pct(_panelW, 2);
        if (_colonW < 2) {
            _colonW = 2;
        }
        _colonX = _timeStartX + (3 * _pitch + _digitW + _extraGap) / 2 - _colonW / 2;
        _colonTopY = _mainRowY + pct(_mainRowH, 25);
        _colonBotY = _mainRowY + pct(_mainRowH, 65);

        // Small seconds on the right side of the main row.
        _secW = pct(_panelW, 5);
        _secH = pct(_panelW, 10);
        _secT = pct(_secW, 23);
        if (_secT < 1) {
            _secT = 1;
        }
        _secPitch = pct(_panelW, 6);
        _secStartX = _panelX + pct(_panelW, 78);
        _secY = _mainRowY + pct(_mainRowH, 7);

        _ampmX = _panelX + _panelW - pct(_panelW, 2);
        _ampmY = _mainRowY + pct(_mainRowH, 6);

        _batteryW = pct(_panelW, 11);
        _batteryH = pct(_panelW, 4);
        if (_batteryH < 4) {
            _batteryH = 4;
        }
        _batteryX = _panelX + pct(_panelW, 80);
        _batteryY = _mainRowY + pct(_mainRowH, 75);

        // Partial-update clip: covers both seconds digits plus a small margin.
        // It stays completely inside the flat cream area of the panel.
        _secondsClipX = _secStartX - 2;
        _secondsClipY = _secY - 2;
        _secondsClipW = _secPitch + _secW + 4;
        _secondsClipH = _secH + 4;
    }

    // ---------------------------------------------------------------- drawing

    // Full redraw: invoked once per minute in low-power mode, and whenever the
    // system requests a repaint.
    function onUpdate(dc as Dc) as Void {
        loadSettings();
        computeLayout();

        var clock = System.getClockTime();
        var now = Time.now();
        var weekdayInfo = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var dateInfo = Gregorian.info(now, Time.FORMAT_SHORT);

        dc.setColor(_bgColor, _bgColor);
        dc.clear();

        // GARMIN / SPORTS wordmarks around the LCD panel.
        drawSpacedText(dc, _cx, _wordmarkTopY, Graphics.FONT_SMALL, "GARMIN", _wordmarkColor);
        drawSpacedText(dc, _cx, _wordmarkBottomY, Graphics.FONT_SMALL, "SPORTS", _wordmarkColor);

        // Cream LCD panel.
        dc.setColor(_lcdBgColor, _lcdBgColor);
        dc.fillRoundedRectangle(_panelX, _panelY, _panelW, _panelH, _panelRadius);
        dc.setColor(_inkColor, _lcdBgColor);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(_panelX, _panelY, _panelW, _panelH, _panelRadius);

        drawPanelGrid(dc);

        drawWeatherCell(dc);
        drawCaloriesCell(dc);
        drawDateCell(dc, weekdayInfo, dateInfo);

        drawTime(dc, clock);
        drawColon(dc);

        if (_showSeconds && _isAwake && _partialUpdatesAllowed) {
            drawSeconds(dc, clock);
        }

        drawAmPm(dc, clock);
        drawBattery(dc, getBatteryPercent());
        drawStatusIcons(dc);

        if (_showStats) {
            drawStepsCell(dc);
            drawStressCell(dc);
            drawHeartRateCell(dc);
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

        var topPad = pct(_topRowH, 10);
        var vx1 = _panelX + _colW;
        var vx2 = _panelX + 2 * _colW;
        dc.drawLine(vx1, _topRowY + topPad, vx1, _mainRowY - topPad);
        dc.drawLine(vx2, _topRowY + topPad, vx2, _mainRowY - topPad);

        if (_showStats) {
            dc.drawLine(left, _bottomRowY, right, _bottomRowY);
            var botPad = pct(_bottomRowH, 10);
            dc.drawLine(vx1, _bottomRowY + botPad, vx1, _bottomRowY + _bottomRowH - botPad);
            dc.drawLine(vx2, _bottomRowY + botPad, vx2, _bottomRowY + _bottomRowH - botPad);
        }

        dc.setPenWidth(1);
    }

    // --------------------------------------------------------- top row cells

    private function drawWeatherCell(dc as Dc) as Void {
        var colX = _panelX;
        var iconSize = pct(_topRowH, 52);
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + pct(_colW, 8);
        var iconY = _topRowY + (_topRowH - iconSize) / 2;

        var tempText = "--";
        var kind = 2;

        var conditions = Weather.getCurrentConditions();
        if (conditions != null) {
            var tempValue = conditions.temperature;
            if (tempValue != null) {
                var temp = (tempValue as Numeric).toFloat();
                var deviceSettings = System.getDeviceSettings();
                if (deviceSettings.temperatureUnits == System.UNIT_STATUTE) {
                    temp = temp * 9.0 / 5.0 + 32.0;
                }
                tempText = roundFloat(temp).toString() + "°";
            }
            var conditionValue = conditions.condition;
            if (conditionValue != null) {
                kind = weatherKind(conditionValue as Number);
            }
        }

        drawWeatherIcon(dc, kind, iconX, iconY, iconSize);

        var textX = iconX + iconSize + pct(_colW, 4);
        var maxW = colX + _colW - pct(_colW, 4) - textX;
        var font = fitFont(dc, tempText, maxW, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, _lcdBgColor);
        dc.drawText(
            textX,
            _topRowY + _topRowH / 2,
            font,
            tempText,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawCaloriesCell(dc as Dc) as Void {
        var colX = _panelX + _colW;
        var iconSize = pct(_topRowH, 46);
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + pct(_colW, 7);
        var iconY = _topRowY + (_topRowH - iconSize) / 2;
        drawFlame(dc, iconX, iconY, iconSize);

        var activeText = formatCalories(getActiveCalories());
        var totalText = formatCalories(getTotalCalories());
        var centerX = colX + pct(_colW, 64);
        var maxW = pct(_colW, 60);
        var topY = _topRowY + pct(_topRowH, 28);
        var botY = _topRowY + pct(_topRowH, 72);

        var activeFont = fitFont(dc, activeText, maxW, Graphics.FONT_XTINY, Graphics.FONT_XTINY);
        var totalFont = fitFont(dc, totalText, maxW, Graphics.FONT_XTINY, Graphics.FONT_XTINY);

        dc.setColor(_inkColor, _lcdBgColor);
        dc.drawText(
            centerX,
            topY,
            activeFont,
            activeText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.drawText(
            centerX,
            botY,
            totalFont,
            totalText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawDateCell(dc as Dc, weekdayInfo as Gregorian.Info, dateInfo as Gregorian.Info) as Void {
        var colX = _panelX + 2 * _colW;
        var centerX = colX + _colW / 2;

        var weekday = (weekdayInfo.day_of_week as String).toUpper();
        var month = dateInfo.month as Number;
        var day = dateInfo.day as Number;
        var dateText = month.format("%02d") + "-" + day.format("%02d");

        var maxW = pct(_colW, 86);
        var weekdayFont = fitFont(dc, weekday, maxW, Graphics.FONT_XTINY, Graphics.FONT_XTINY);
        var dateFont = fitFont(dc, dateText, maxW, Graphics.FONT_XTINY, Graphics.FONT_XTINY);
        var topY = _topRowY + pct(_topRowH, 28);
        var botY = _topRowY + pct(_topRowH, 72);

        dc.setColor(_inkColor, _lcdBgColor);
        dc.drawText(
            centerX,
            topY,
            weekdayFont,
            weekday,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.drawText(
            centerX,
            botY,
            dateFont,
            dateText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // -------------------------------------------------------- bottom row cells

    private function drawStepsCell(dc as Dc) as Void {
        var colX = _panelX;
        var iconSize = pct(_bottomRowH, 52);
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + pct(_colW, 7);
        var iconY = _bottomRowY + (_bottomRowH - iconSize) / 2;
        drawFootprint(dc, iconX, iconY, iconSize);

        var text = getStepCount().toString();
        var textX = iconX + iconSize + pct(_colW, 3);
        var maxW = colX + _colW - pct(_colW, 4) - textX;
        var font = fitFont(dc, text, maxW, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, _lcdBgColor);
        dc.drawText(
            textX,
            _bottomRowY + _bottomRowH / 2,
            font,
            text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawStressCell(dc as Dc) as Void {
        var colX = _panelX + _colW;
        var iconSize = pct(_bottomRowH, 54);
        if (iconSize < 10) {
            iconSize = 10;
        }
        var iconX = colX + pct(_colW, 7);
        var iconY = _bottomRowY + (_bottomRowH - iconSize) / 2;
        drawGauge(dc, iconX, iconY, iconSize);

        var text = getStressText();
        var textX = iconX + iconSize + pct(_colW, 3);
        var maxW = colX + _colW - pct(_colW, 4) - textX;
        var font = fitFont(dc, text, maxW, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, _lcdBgColor);
        dc.drawText(
            textX,
            _bottomRowY + _bottomRowH / 2,
            font,
            text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    private function drawHeartRateCell(dc as Dc) as Void {
        var colX = _panelX + 2 * _colW;
        var iconW = pct(_colW, 26);
        var iconH = pct(_bottomRowH, 40);
        var iconX = colX + pct(_colW, 6);
        var iconY = _bottomRowY + (_bottomRowH - iconH) / 2;
        drawEcg(dc, iconX, iconY, iconW, iconH);

        var text = formatHeartRate();
        var textX = iconX + iconW + pct(_colW, 4);
        var maxW = colX + _colW - pct(_colW, 4) - textX;
        var font = fitFont(dc, text, maxW, Graphics.FONT_TINY, Graphics.FONT_XTINY);
        dc.setColor(_inkColor, _lcdBgColor);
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
        var is24Hour = true;

        if (_timeFormat == 2) {
            is24Hour = false;
        } else if (_timeFormat == 1) {
            is24Hour = true;
        } else {
            var settings = System.getDeviceSettings();
            is24Hour = settings.is24Hour;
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

        var x0 = _timeStartX;
        var x1 = x0 + _pitch;
        var x2 = x1 + _pitch + _extraGap;
        var x3 = x2 + _pitch;

        drawDigit(dc, x0, _timeY, _digitW, _digitH, _digitT, d0);
        drawDigit(dc, x1, _timeY, _digitW, _digitH, _digitT, d1);
        drawDigit(dc, x2, _timeY, _digitW, _digitH, _digitT, d2);
        drawDigit(dc, x3, _timeY, _digitW, _digitH, _digitT, d3);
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
        var d0 = sec / 10;
        var d1 = sec % 10;
        drawDigit(dc, _secStartX, _secY, _secW, _secH, _secT, d0);
        drawDigit(dc, _secStartX + _secPitch, _secY, _secW, _secH, _secT, d1);
    }

    private function drawAmPm(dc as Dc, clock as System.ClockTime) as Void {
        var is24Hour = true;
        if (_timeFormat == 2) {
            is24Hour = false;
        } else if (_timeFormat == 1) {
            is24Hour = true;
        } else {
            is24Hour = System.getDeviceSettings().is24Hour;
        }
        if (is24Hour) {
            return;
        }

        var isAm = clock.hour < 12;
        var fontH = dc.getFontHeight(Graphics.FONT_XTINY);
        var y1 = _ampmY + fontH / 2;
        var y2 = y1 + fontH;

        dc.setColor(isAm ? _inkColor : _ghostColor, _lcdBgColor);
        dc.drawText(
            _ampmX,
            y1,
            Graphics.FONT_XTINY,
            "AM",
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
        );
        dc.setColor(isAm ? _ghostColor : _inkColor, _lcdBgColor);
        dc.drawText(
            _ampmX,
            y2,
            Graphics.FONT_XTINY,
            "PM",
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // Draws one seven-segment digit (or nothing for digit < 0).
    private function drawDigit(
        dc as Dc,
        x as Number,
        y as Number,
        w as Number,
        h as Number,
        t as Number,
        digit as Number
    ) as Void {
        if (digit < 0 || digit > 9) {
            return;
        }

        var masks = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111];
        var mask = masks[digit];

        for (var segment = 0; segment < 7; segment++) {
            var on = (mask & (1 << segment)) != 0;
            dc.setColor(on ? _inkColor : _ghostColor, _lcdBgColor);
            drawSegment(dc, segment, x, y, w, h, t);
        }
    }

    // One flared trapezoid segment. Coordinates mirror the design's SVG
    // polygon generator, with segment index 0=A (top) ... 6=G (middle).
    private function drawSegment(
        dc as Dc,
        segment as Number,
        x as Number,
        y as Number,
        w as Number,
        h as Number,
        t as Number
    ) as Void {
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

        if (segment == 0) {
            // A — top horizontal
            dc.fillPolygon([
                [ox + leftTip - barSlide, oy + halfT - barSlide],
                [ox + tf + g - 2.0 * barSlide, oy],
                [ox + wf - tf - g + 2.0 * barSlide, oy],
                [ox + rightTip + barSlide, oy + halfT - barSlide],
                [ox + wf - tf - g, oy + tf],
                [ox + tf + g, oy + tf]
            ]);
        } else if (segment == 1) {
            // B — upper right vertical
            dc.fillPolygon([
                [ox + wf - halfT + sideSlide, oy + topTip - sideSlide],
                [ox + wf, oy + tf + g - 2.0 * sideSlide],
                [ox + wf, oy + halfH - g - halfT + 2.0 * sideSlide],
                [ox + wf - halfT + sideSlide, oy + halfH - g + sideSlide],
                [ox + wf - tf, oy + halfH - g - halfT],
                [ox + wf - tf, oy + tf + g]
            ]);
        } else if (segment == 2) {
            // C — lower right vertical
            dc.fillPolygon([
                [ox + wf - halfT + sideSlide, oy + halfH + g - sideSlide],
                [ox + wf, oy + halfH + g + halfT - 2.0 * sideSlide],
                [ox + wf, oy + hf - tf - g + 2.0 * sideSlide],
                [ox + wf - halfT + sideSlide, oy + hf - halfT - g + sideSlide],
                [ox + wf - tf, oy + hf - tf - g],
                [ox + wf - tf, oy + halfH + g + halfT]
            ]);
        } else if (segment == 3) {
            // D — bottom horizontal
            dc.fillPolygon([
                [ox + leftTip - barSlide, oy + hf - halfT + barSlide],
                [ox + tf + g, oy + hf - tf],
                [ox + wf - tf - g, oy + hf - tf],
                [ox + rightTip + barSlide, oy + hf - halfT + barSlide],
                [ox + wf - tf - g + 2.0 * barSlide, oy + hf],
                [ox + tf + g - 2.0 * barSlide, oy + hf]
            ]);
        } else if (segment == 4) {
            // E — lower left vertical
            dc.fillPolygon([
                [ox + halfT - sideSlide, oy + halfH + g - sideSlide],
                [ox + tf, oy + halfH + g + halfT],
                [ox + tf, oy + hf - tf - g],
                [ox + halfT - sideSlide, oy + hf - halfT - g + sideSlide],
                [ox, oy + hf - tf - g + 2.0 * sideSlide],
                [ox, oy + halfH + g + halfT - 2.0 * sideSlide]
            ]);
        } else if (segment == 5) {
            // F — upper left vertical
            dc.fillPolygon([
                [ox + halfT - sideSlide, oy + topTip - sideSlide],
                [ox + tf, oy + tf + g],
                [ox + tf, oy + halfH - g - halfT],
                [ox + halfT - sideSlide, oy + halfH - g + sideSlide],
                [ox, oy + halfH - g - halfT + 2.0 * sideSlide],
                [ox, oy + tf + g - 2.0 * sideSlide]
            ]);
        } else {
            // G — middle horizontal
            dc.fillPolygon([
                [ox + leftTip, oy + halfH],
                [ox + tf + g, oy + halfH - halfT],
                [ox + wf - tf - g, oy + halfH - halfT],
                [ox + rightTip, oy + halfH],
                [ox + wf - tf - g, oy + halfH + halfT],
                [ox + tf + g, oy + halfH + halfT]
            ]);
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
        var deviceSettings = System.getDeviceSettings();
        var iconSize = pct(_panelW, 4);
        if (iconSize < 8) {
            iconSize = 8;
        }
        var iconY = _batteryY - iconSize - 1;
        var iconX = _batteryX;

        if (deviceSettings.alarmCount > 0) {
            drawAlarmIcon(dc, iconX, iconY, iconSize);
            iconX += iconSize + 2;
        }
        if (deviceSettings.notificationCount > 0) {
            drawEnvelopeIcon(dc, iconX, iconY, iconSize);
        }
    }

    private function drawAlarmIcon(dc as Dc, x as Number, y as Number, s as Number) as Void {
        var cx = x + s / 2;
        var cy = y + s / 2;
        var r = pct(s, 38);
        if (r < 3) {
            r = 3;
        }
        dc.setColor(_inkColor, _lcdBgColor);
        dc.setPenWidth(1);
        dc.drawCircle(cx, cy, r);
        dc.drawLine(cx, cy, cx, cy - pct(r, 65));
        dc.drawLine(cx, cy, cx + pct(r, 55), cy + pct(r, 35));
    }

    private function drawEnvelopeIcon(dc as Dc, x as Number, y as Number, s as Number) as Void {
        var top = y + pct(s, 15);
        var bodyH = pct(s, 70);
        var cx = x + s / 2;
        dc.setColor(_inkColor, _lcdBgColor);
        dc.setPenWidth(1);
        dc.drawRectangle(x, top, s, bodyH);
        dc.drawLine(x, top, cx, top + pct(bodyH, 55));
        dc.drawLine(x + s, top, cx, top + pct(bodyH, 55));
    }

    // -------------------------------------------------------------- icon art

    private function drawWeatherIcon(dc as Dc, kind as Number, x as Number, y as Number, s as Number) as Void {
        var cx = x + s / 2;
        var cy = y + s / 2;

        if (kind == 0) {
            // Sunny
            drawSun(dc, cx, cy, s);
        } else if (kind == 1) {
            // Partly cloudy: sun behind a cloud, with a cream gap around cloud.
            drawSun(dc, x + pct(s, 34), y + pct(s, 36), pct(s, 64));
            var cloudCx = cx + pct(s, 6);
            var cloudCy = cy + pct(s, 14);
            drawCloud(dc, cloudCx, cloudCy, pct(s, 88), _lcdBgColor);
            drawCloud(dc, cloudCx, cloudCy, pct(s, 72), _inkColor);
        } else if (kind == 3) {
            // Rain
            var cloudCy = y + pct(s, 36);
            drawCloud(dc, cx, cloudCy, pct(s, 86), _inkColor);
            dc.setColor(_inkColor, _lcdBgColor);
            dc.setPenWidth(maxInt(1, pct(s, 8)));
            var dropTop = y + pct(s, 72);
            var dropBot = y + pct(s, 92);
            dc.drawLine(cx - pct(s, 22), dropTop, cx - pct(s, 28), dropBot);
            dc.drawLine(cx, dropTop, cx - pct(s, 6), dropBot);
            dc.drawLine(cx + pct(s, 22), dropTop, cx + pct(s, 16), dropBot);
        } else if (kind == 4) {
            // Pouring rain
            var cloudCy = y + pct(s, 34);
            drawCloud(dc, cx, cloudCy, pct(s, 86), _inkColor);
            dc.setColor(_inkColor, _lcdBgColor);
            dc.setPenWidth(maxInt(1, pct(s, 8)));
            var dropTop = y + pct(s, 68);
            var dropBot = y + pct(s, 97);
            dc.drawLine(cx - pct(s, 28), dropTop, cx - pct(s, 36), dropBot);
            dc.drawLine(cx - pct(s, 8), dropTop, cx - pct(s, 16), dropBot);
            dc.drawLine(cx + pct(s, 12), dropTop, cx + pct(s, 4), dropBot);
            dc.drawLine(cx + pct(s, 32), dropTop, cx + pct(s, 24), dropBot);
        } else if (kind == 5) {
            // Snow
            var cloudCy = y + pct(s, 34);
            drawCloud(dc, cx, cloudCy, pct(s, 86), _inkColor);
            dc.setColor(_inkColor, _lcdBgColor);
            var flakeY = y + pct(s, 84);
            var flakeR = pct(s, 7);
            if (flakeR < 1) {
                flakeR = 1;
            }
            dc.fillCircle(cx - pct(s, 24), flakeY, flakeR);
            dc.fillCircle(cx, flakeY + pct(s, 4), flakeR);
            dc.fillCircle(cx + pct(s, 24), flakeY, flakeR);
        } else if (kind == 6) {
            // Thunderstorm
            var cloudCy = y + pct(s, 34);
            drawCloud(dc, cx, cloudCy, pct(s, 86), _inkColor);
            dc.setColor(_inkColor, _lcdBgColor);
            dc.fillPolygon([
                [cx + pct(s, 2), y + pct(s, 62)],
                [cx - pct(s, 14), y + pct(s, 82)],
                [cx - pct(s, 2), y + pct(s, 82)],
                [cx - pct(s, 8), y + pct(s, 100)],
                [cx + pct(s, 16), y + pct(s, 76)],
                [cx + pct(s, 4), y + pct(s, 76)],
                [cx + pct(s, 12), y + pct(s, 62)]
            ]);
        } else if (kind == 7) {
            // Fog / haze
            drawCloud(dc, cx, y + pct(s, 32), pct(s, 86), _inkColor);
            dc.setColor(_inkColor, _lcdBgColor);
            dc.setPenWidth(maxInt(1, pct(s, 8)));
            dc.drawLine(x + pct(s, 10), y + pct(s, 68), x + pct(s, 90), y + pct(s, 68));
            dc.drawLine(x + pct(s, 18), y + pct(s, 82), x + pct(s, 82), y + pct(s, 82));
            dc.drawLine(x + pct(s, 8), y + pct(s, 96), x + pct(s, 90), y + pct(s, 96));
        } else {
            // Cloudy / unknown
            drawCloud(dc, cx, cy, pct(s, 90), _inkColor);
        }
        dc.setPenWidth(1);
    }

    private function drawSun(dc as Dc, cx as Number, cy as Number, s as Number) as Void {
        dc.setColor(_inkColor, _lcdBgColor);
        dc.fillCircle(cx, cy, pct(s, 27));
        dc.setPenWidth(maxInt(1, pct(s, 8)));
        var r1 = pct(s, 36);
        var r2 = pct(s, 48);
        dc.drawLine(cx - r2, cy, cx - r1, cy);
        dc.drawLine(cx + r1, cy, cx + r2, cy);
        dc.drawLine(cx, cy - r2, cx, cy - r1);
        dc.drawLine(cx, cy + r1, cx, cy + r2);
        var d1 = pct(s, 25);
        var d2 = pct(s, 34);
        dc.drawLine(cx - d2, cy - d2, cx - d1, cy - d1);
        dc.drawLine(cx + d1, cy - d1, cx + d2, cy - d2);
        dc.drawLine(cx - d2, cy + d2, cx - d1, cy + d1);
        dc.drawLine(cx + d1, cy + d1, cx + d2, cy + d2);
    }

    private function drawCloud(dc as Dc, cx as Number, cy as Number, w as Number, color as Number) as Void {
        var h = pct(w, 62);
        var left = cx - w / 2;
        var top = cy - h / 2;
        dc.setColor(color, color);
        dc.fillRoundedRectangle(left, top + pct(h, 42), w, pct(h, 53), pct(h, 24));
        dc.fillCircle(left + pct(w, 27), top + pct(h, 58), pct(h, 30));
        dc.fillCircle(left + pct(w, 50), top + pct(h, 34), pct(h, 36));
        dc.fillCircle(left + pct(w, 73), top + pct(h, 58), pct(h, 32));
    }

    private function drawFlame(dc as Dc, x as Number, y as Number, s as Number) as Void {
        var w = s;
        var h = s;
        dc.setColor(_inkColor, _lcdBgColor);
        dc.fillPolygon([
            [x + pct(w, 50), y],
            [x + pct(w, 68), y + pct(h, 24)],
            [x + pct(w, 63), y + pct(h, 43)],
            [x + pct(w, 80), y + pct(h, 34)],
            [x + pct(w, 90), y + pct(h, 64)],
            [x + pct(w, 78), y + pct(h, 90)],
            [x + pct(w, 50), y + h],
            [x + pct(w, 22), y + pct(h, 90)],
            [x + pct(w, 10), y + pct(h, 64)],
            [x + pct(w, 20), y + pct(h, 40)],
            [x + pct(w, 35), y + pct(h, 52)],
            [x + pct(w, 35), y + pct(h, 25)]
        ]);
        dc.setColor(_lcdBgColor, _lcdBgColor);
        dc.fillPolygon([
            [x + pct(w, 50), y + pct(h, 50)],
            [x + pct(w, 62), y + pct(h, 72)],
            [x + pct(w, 55), y + pct(h, 90)],
            [x + pct(w, 45), y + pct(h, 90)],
            [x + pct(w, 38), y + pct(h, 72)]
        ]);
    }

    private function drawFootprint(dc as Dc, x as Number, y as Number, s as Number) as Void {
        var cx = x + s / 2;
        dc.setColor(_inkColor, _lcdBgColor);
        // Forefoot / sole and heel.
        dc.fillEllipse(cx, y + pct(s, 36), pct(s, 30), pct(s, 32));
        dc.fillEllipse(cx, y + pct(s, 79), pct(s, 24), pct(s, 19));
        // Small toe marks.
        dc.fillCircle(cx - pct(s, 30), y + pct(s, 24), pct(s, 8));
        dc.fillCircle(cx - pct(s, 30), y + pct(s, 48), pct(s, 8));
        dc.fillCircle(cx - pct(s, 30), y + pct(s, 70), pct(s, 8));
    }

    private function drawGauge(dc as Dc, x as Number, y as Number, s as Number) as Void {
        var cx = x + s / 2;
        var cy = y + pct(s, 58);
        var r = pct(s, 38);
        dc.setColor(_inkColor, _lcdBgColor);
        dc.setPenWidth(maxInt(1, pct(s, 11)));
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, 180.0, 0.0);
        dc.setPenWidth(maxInt(1, pct(s, 8)));
        dc.drawLine(cx, cy, cx + pct(r, 55), cy - pct(r, 55));
        dc.fillCircle(cx, cy, maxInt(1, pct(s, 9)));
        dc.setPenWidth(1);
    }

    private function drawEcg(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Void {
        dc.setColor(_inkColor, _lcdBgColor);
        dc.setPenWidth(maxInt(1, pct(h, 16)));
        var baseY = y + pct(h, 58);
        var x0 = x;
        var x1 = x + pct(w, 20);
        var x2 = x + pct(w, 32);
        var x3 = x + pct(w, 44);
        var x4 = x + pct(w, 56);
        var x5 = x + pct(w, 68);
        var x6 = x + pct(w, 80);
        var x7 = x + w;
        dc.drawLine(x0, baseY, x1, baseY);
        dc.drawLine(x1, baseY, x2, y + pct(h, 15));
        dc.drawLine(x2, y + pct(h, 15), x3, y + pct(h, 95));
        dc.drawLine(x3, y + pct(h, 95), x4, y + pct(h, 5));
        dc.drawLine(x4, y + pct(h, 5), x5, y + pct(h, 95));
        dc.drawLine(x5, y + pct(h, 95), x6, baseY);
        dc.drawLine(x6, baseY, x7, baseY);
        dc.setPenWidth(1);
    }

    // ------------------------------------------------------------- wordmarks

    private function drawSpacedText(
        dc as Dc,
        centerX as Number,
        centerY as Number,
        font as Graphics.FontType,
        text as String,
        color as Number
    ) as Void {
        var spacing = maxInt(1, pct(_minDim, 1));
        var total = 0;
        var count = text.length();
        for (var i = 0; i < count; i++) {
            var ch = text.substring(i, i + 1) as String;
            total += dc.getTextWidthInPixels(ch, font) + spacing;
        }
        total -= spacing;

        var x = centerX - total / 2;
        dc.setColor(color, _bgColor);
        for (var i = 0; i < count; i++) {
            var ch = text.substring(i, i + 1) as String;
            var chWidth = dc.getTextWidthInPixels(ch, font);
            dc.drawText(
                x,
                centerY,
                font,
                ch,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
            );
            x += chWidth + spacing;
        }
    }

    // ------------------------------------------------------------------ data

    private function getStepCount() as Number {
        var info = ActivityMonitor.getInfo();
        var steps = info.steps;
        if (steps != null) {
            return steps as Number;
        }
        return 0;
    }

    private function getTotalCalories() as Number {
        var info = ActivityMonitor.getInfo();
        var calories = info.calories;
        if (calories != null) {
            return calories as Number;
        }
        return 0;
    }

    private function getActiveCalories() as Number {
        var info = Activity.getActivityInfo();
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

    private function getStressText() as String {
        var info = ActivityMonitor.getInfo();
        var stress = info.stressScore;
        if (stress != null) {
            var value = stress as Number;
            if (value >= 0 && value <= 100) {
                return value.toString();
            }
        }
        return "--";
    }

    private function formatHeartRate() as String {
        var info = Activity.getActivityInfo();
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
