import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Aurora Face — main watch face view.
//
// The whole face is drawn directly to the device context (no layout XML), so
// the same code adapts to every supported screen size and shape. Geometry is
// expressed as a fraction of the smaller screen dimension, and built-in
// scalable fonts are used so text stays proportional across devices.
class AuroraView extends WatchUi.WatchFace {

    // ---------------------------------------------------------------- layout
    private var _width as Number = 0;
    private var _height as Number = 0;
    private var _cx as Number = 0;
    private var _cy as Number = 0;
    private var _minDim as Number = 0;
    private var _radius as Number = 0;

    private var _ringRadius as Number = 0;
    private var _ringWidth as Number = 0;
    private var _ringGlowWidth as Number = 0;

    private var _dateY as Number = 0;
    private var _timeY as Number = 0;
    private var _secondsY as Number = 0;
    private var _dividerY as Number = 0;
    private var _statsValueY as Number = 0;
    private var _statsLabelY as Number = 0;
    private var _columnOffset as Number = 0;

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
    private var _accentColor as Number = 0x2DE2C5;
    private var _bgColor as Number = 0x000000;

    // Derived colors (recomputed whenever settings change).
    private var _primaryColor as Number = 0xFFFFFF;
    private var _secondaryColor as Number = 0xB8C6D4;
    private var _trackColor as Number = 0x2A3A46;
    private var _ringGlowColor as Number = 0x176F66;
    private var _dividerColor as Number = 0x1F9C8A;
    private var _haloOuterColor as Number = 0x06130F;
    private var _haloInnerColor as Number = 0x0B201C;

    // Localized labels, loaded once the resource table is available.
    private var _labelSteps as String = "STEPS";
    private var _labelHeartRate as String = "HR";
    private var _labelBattery as String = "BAT";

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

        // Progress ring: sits just inside the bezel so it never clips.
        _ringWidth = ((_minDim * 15) / 1000).toNumber();
        if (_ringWidth < 3) {
            _ringWidth = 3;
        }
        _ringGlowWidth = _ringWidth < 2 ? 2 : _ringWidth;
        _ringRadius = _radius - pct(_minDim, 3) - _ringWidth / 2;

        // Vertical rhythm, as fractions of the radius.
        _dateY = _cy - pct(_radius, 44);
        _timeY = _cy - pct(_radius, 5);
        _secondsY = _cy + pct(_radius, 19);
        _dividerY = _cy + pct(_radius, 30);
        _statsValueY = _cy + pct(_radius, 43);
        _statsLabelY = _cy + pct(_radius, 59);
        _columnOffset = pct(_radius, 42);

        // Clip region for partial (once-per-second) seconds updates. It lies
        // completely inside the inner halo circle, so clearing it with the
        // halo color never leaves artifacts.
        _secondsClipW = pct(_radius, 34);
        _secondsClipH = pct(_radius, 22);
        _secondsClipX = _cx - _secondsClipW / 2;
        _secondsClipY = _secondsY - _secondsClipH / 2;

        _labelSteps = WatchUi.loadResource(Rez.Strings.LabelSteps) as String;
        _labelHeartRate = WatchUi.loadResource(Rez.Strings.LabelHeartRate) as String;
        _labelBattery = WatchUi.loadResource(Rez.Strings.LabelBattery) as String;

        loadSettings();
    }

    // Called when the watch face is shown.
    function onShow() as Void {
        loadSettings();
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
        _accentColor = readNumber("AccentColor", 0x2DE2C5);
        _bgColor = readNumber("BackgroundColor", 0x000000);

        // Derive the supporting palette from the accent and background colors
        // so every theme stays coherent.
        _primaryColor = 0xFFFFFF;
        _secondaryColor = blendColor(0xB8C6D4, _bgColor, 88);
        _trackColor = blendColor(_secondaryColor, _bgColor, 24);
        _ringGlowColor = blendColor(_accentColor, _bgColor, 32);
        _dividerColor = blendColor(_accentColor, _bgColor, 55);
        _haloOuterColor = blendColor(_accentColor, _bgColor, 5);
        _haloInnerColor = blendColor(_accentColor, _bgColor, 10);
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

    // ---------------------------------------------------------------- drawing

    // Full redraw: invoked once per minute in low-power mode, and whenever the
    // system requests a repaint.
    function onUpdate(dc as Dc) as Void {
        loadSettings();

        var clock = System.getClockTime();
        var now = Time.now();
        var date = Gregorian.info(now, Time.FORMAT_MEDIUM);

        dc.setColor(_bgColor, _bgColor);
        dc.clear();

        // Soft concentric halos for depth on AMOLED displays.
        dc.setColor(_haloOuterColor, _haloOuterColor);
        dc.fillCircle(_cx, _cy, pct(_radius, 68));
        dc.setColor(_haloInnerColor, _haloInnerColor);
        dc.fillCircle(_cx, _cy, pct(_radius, 46));

        drawActivityRing(dc);

        drawDate(dc, date);
        drawTime(dc, clock);

        if (_showStats) {
            drawStats(dc);
        }

        if (_showSeconds && _isAwake && _partialUpdatesAllowed) {
            drawSeconds(dc, clock);
        }
    }

    // Partial update: called once per second on devices that support it.
    // Only the tiny seconds region is repainted, keeping power use minimal.
    function onPartialUpdate(dc as Dc) as Void {
        if (!_isAwake || !_partialUpdatesAllowed || !_showSeconds) {
            return;
        }

        dc.setClip(_secondsClipX, _secondsClipY, _secondsClipW, _secondsClipH);
        dc.setColor(_haloInnerColor, _haloInnerColor);
        dc.fillRectangle(_secondsClipX, _secondsClipY, _secondsClipW, _secondsClipH);

        var clock = System.getClockTime();
        drawSeconds(dc, clock);
        dc.clearClip();
    }

    // Draws the step-goal progress ring around the edge.
    private function drawActivityRing(dc as Dc) as Void {
        var progress = getStepProgress();

        // Track (full circle).
        dc.setColor(_trackColor, _trackColor);
        dc.setPenWidth(_ringWidth);
        dc.drawCircle(_cx, _cy, _ringRadius);

        if (progress <= 0.0) {
            return;
        }

        var startAngle = 90.0; // 12 o'clock
        var endAngle = 90.0 - (360.0 * progress);

        if (progress >= 0.999) {
            // Full circle: equal start/end angles draw the whole ring.
            dc.setColor(_ringGlowColor, _ringGlowColor);
            dc.setPenWidth(_ringWidth + _ringGlowWidth);
            dc.drawCircle(_cx, _cy, _ringRadius);
            dc.setColor(_accentColor, _accentColor);
            dc.setPenWidth(_ringWidth);
            dc.drawCircle(_cx, _cy, _ringRadius);
        } else {
            // Soft glow arc underneath, then the crisp accent arc on top.
            dc.setColor(_ringGlowColor, _ringGlowColor);
            dc.setPenWidth(_ringWidth + _ringGlowWidth);
            dc.drawArc(_cx, _cy, _ringRadius, Graphics.ARC_CLOCKWISE, startAngle, endAngle);

            dc.setColor(_accentColor, _accentColor);
            dc.setPenWidth(_ringWidth);
            dc.drawArc(_cx, _cy, _ringRadius, Graphics.ARC_CLOCKWISE, startAngle, endAngle);
        }
    }

    // Date line: accent-colored weekday followed by a muted month/day.
    private function drawDate(dc as Dc, info as Gregorian.Info) as Void {
        var weekday = (info.day_of_week as String).toUpper();
        var rest = (info.month as String) + " · " + info.day.toString();
        var font = Graphics.FONT_TINY;
        var gap = pct(_radius, 3);

        var weekdayWidth = dc.getTextWidthInPixels(weekday, font);
        var restWidth = dc.getTextWidthInPixels(rest, font);

        // Fall back to the smaller font if a localized date would be too wide
        // for the ring (e.g. long month names on small screens).
        var maxWidth = (_ringRadius - _ringWidth) * 2;
        if (weekdayWidth + gap + restWidth > maxWidth) {
            font = Graphics.FONT_XTINY;
            weekdayWidth = dc.getTextWidthInPixels(weekday, font);
            restWidth = dc.getTextWidthInPixels(rest, font);
        }

        var startX = _cx - (weekdayWidth + gap + restWidth) / 2;
        var justify = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;

        dc.setColor(_accentColor, _bgColor);
        dc.drawText(startX, _dateY, font, weekday, justify);

        dc.setColor(_secondaryColor, _bgColor);
        dc.drawText(startX + weekdayWidth + gap, _dateY, font, rest, justify);
    }

    // Large centered time. 12-hour mode appends a small AM/PM suffix.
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

        var timeText;
        var suffix = "";

        if (is24Hour) {
            timeText = hour.format("%02d") + ":" + minute.format("%02d");
        } else {
            var hour12 = hour % 12;
            if (hour12 == 0) {
                hour12 = 12;
            }
            timeText = hour12.toString() + ":" + minute.format("%02d");
            suffix = hour < 12 ? "AM" : "PM";
        }

        var font = Graphics.FONT_LARGE;
        var timeWidth = dc.getTextWidthInPixels(timeText, font);

        dc.setColor(_primaryColor, _bgColor);
        dc.drawText(
            _cx,
            _timeY,
            font,
            timeText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        if (suffix.length() > 0) {
            var suffixFont = Graphics.FONT_XTINY;
            var suffixX = _cx + timeWidth / 2 + pct(_radius, 2);
            var suffixY = _timeY + pct(_radius, 5);
            dc.setColor(_accentColor, _bgColor);
            dc.drawText(
                suffixX,
                suffixY,
                suffixFont,
                suffix,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }

    // Seconds readout centered under the time (drawn in full and partial updates).
    private function drawSeconds(dc as Dc, clock as System.ClockTime) as Void {
        dc.setColor(_accentColor, _bgColor);
        dc.drawText(
            _cx,
            _secondsY,
            Graphics.FONT_XTINY,
            clock.sec.format("%02d"),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // Divider plus three stat columns: steps, heart rate, battery.
    private function drawStats(dc as Dc) as Void {
        var dividerHalf = pct(_radius, 16);
        var dividerPen = (_minDim / 200).toNumber();
        if (dividerPen < 2) {
            dividerPen = 2;
        }
        dc.setColor(_dividerColor, _dividerColor);
        dc.setPenWidth(dividerPen);
        dc.drawLine(_cx - dividerHalf, _dividerY, _cx + dividerHalf, _dividerY);

        var valueFont = Graphics.FONT_SMALL;
        var labelFont = Graphics.FONT_XTINY;

        // --- Steps ---
        var stepsText = formatSteps(getStepCount());
        drawStatColumn(dc, _cx - _columnOffset, _accentColor, stepsText, _labelSteps,
            valueFont, labelFont);

        // --- Heart rate ---
        var heartRateText = formatHeartRate();
        drawStatColumn(dc, _cx, _primaryColor, heartRateText, _labelHeartRate,
            valueFont, labelFont);

        // --- Battery ---
        var battery = getBatteryPercent();
        var batteryColor = battery <= 20 ? 0xFF6B6B : _primaryColor;
        var batteryText = battery.toString() + "%";
        drawStatColumn(dc, _cx + _columnOffset, batteryColor, batteryText, _labelBattery,
            valueFont, labelFont);
    }

    private function drawStatColumn(
        dc as Dc,
        x as Number,
        valueColor as Number,
        valueText as String,
        labelText as String,
        valueFont as Graphics.FontType,
        labelFont as Graphics.FontType
    ) as Void {
        dc.setColor(valueColor, _bgColor);
        dc.drawText(
            x,
            _statsValueY,
            valueFont,
            valueText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(_secondaryColor, _bgColor);
        dc.drawText(
            x,
            _statsLabelY,
            labelFont,
            labelText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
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

    private function getStepProgress() as Float {
        var info = ActivityMonitor.getInfo();
        var stepsValue = info.steps;
        var goalValue = info.stepGoal;

        if (stepsValue == null || goalValue == null) {
            return 0.0;
        }

        var steps = stepsValue as Number;
        var goal = goalValue as Number;
        if (goal <= 0) {
            return 0.0;
        }

        var progress = steps.toFloat() / goal.toFloat();
        if (progress < 0.0) {
            return 0.0;
        }
        if (progress > 1.0) {
            return 1.0;
        }
        return progress;
    }

    // Compact step display: 8420 -> "8.4k", 8000 -> "8k", 12345 -> "12k",
    // 950 -> "950". Values >= 10000 drop the decimal to fit small screens.
    private function formatSteps(steps as Number) as String {
        if (steps >= 10000) {
            return (steps / 1000).toNumber().toString() + "k";
        }
        if (steps >= 1000) {
            var thousands = (steps / 1000).toNumber();
            var tenths = ((steps % 1000) / 100).toNumber();
            if (tenths == 0) {
                return thousands.toString() + "k";
            }
            return thousands.toString() + "." + tenths.toString() + "k";
        }
        return steps.toString();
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

    // --------------------------------------------------------------- helpers

    // Integer percentage of a value (rounded toward zero).
    private function pct(value as Number, percent as Number) as Number {
        return ((value * percent) / 100).toNumber();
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
