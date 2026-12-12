import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Icons drawn with primitives (the Instinct system fonts have no symbol glyphs).
enum {
    ICON_STEPS,
    ICON_BATTERY,
    ICON_SUNRISE,
    ICON_SUNSET,
    ICON_ELEVATION,
    ICON_NOTIFY
}

// Layout, top to bottom:
//   date / time (top left)   circle: second time zone
//   steps          battery
//   sunrise        sunset
//   notifications  elevation
class DualTzView extends WatchUi.WatchFace {
    hidden const ICON_W = 15;
    hidden const ICON_GAP = 4;

    hidden var _cities as Array;

    // Settings
    hidden var _city as Number = 1;
    hidden var _customOffsetHrs as Float = 0.0;
    hidden var _label as String = "";
    hidden var _dark as Boolean = false;
    hidden var _battDays as Boolean = false;
    hidden var _bg as Number = Graphics.COLOR_WHITE;

    // Second-timezone offset cache (DST changes rarely; lookup isn't free)
    hidden var _tzOffsetSec as Number = 0;
    hidden var _tzComputedAt as Number = -1;

    // Sunrise/sunset cache: [rise, set] as unix seconds (or null), keyed by local day + location
    hidden var _sunKey as String = "";
    hidden var _sun as Array = [null, null];
    // Last location written to Storage (memory copy, so we can skip redundant writes/reads)
    hidden var _savedLoc as Array? = null;

    function initialize() {
        WatchFace.initialize();
        _cities = Cities.table();
        loadSettings();
    }

    function loadSettings() as Void {
        var c = Application.Properties.getValue("TzCity");
        _city = (c instanceof Number && c >= 0 && c < _cities.size()) ? c : 1;
        var off = Application.Properties.getValue("TzOffset");
        _customOffsetHrs = (off instanceof Number || off instanceof Float || off instanceof Double) ? off.toFloat() : 0.0;
        var lbl = Application.Properties.getValue("TzLabel");
        _label = (lbl instanceof String) ? lbl.toUpper() : "";
        var dark = Application.Properties.getValue("Dark");
        _dark = (dark instanceof Boolean) ? dark : false;
        var bd = Application.Properties.getValue("BattDays");
        _battDays = (bd instanceof Boolean) ? bd : false;
        _tzComputedAt = -1;
    }

    // ---------------------------------------------------------------- drawing

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var fg = _dark ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK;
        var bg = _dark ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
        _bg = bg;
        dc.setColor(fg, bg);
        dc.clear();
        dc.setColor(fg, Graphics.COLOR_TRANSPARENT);

        var now = Time.now();
        var clock = System.getClockTime();
        var settings = System.getDeviceSettings();
        var is24 = settings.is24Hour;

        // --- subscreen geometry
        var sx = (w * 0.64).toNumber();
        var sy = (h * 0.06).toNumber();
        var sw = (w * 0.30).toNumber();
        var sh = sw;
        if (WatchUi has :getSubscreen) {
            var sub = WatchUi.getSubscreen();
            if (sub != null) {
                sx = sub.x;
                sy = sub.y;
                sw = sub.width;
                sh = sub.height;
            }
        }
        var scx = sx + sw / 2;
        var scy = sy + sh / 2;

        // --- circle: second time zone (label over time)
        drawSecondTz(dc, now, clock, is24, scx, scy, sw);

        // --- top-left block (beside the circle): date, with the time under it
        var blockL = 6;
        var blockR = sx - 8; // clear the circle's bezel
        var blockCx = (blockL + blockR) / 2;

        var med = Gregorian.info(now, Time.FORMAT_MEDIUM);
        var dateStr = med.day_of_week.toString().toUpper() + " " + med.day.format("%d");
        var dateFont = Graphics.FONT_SMALL;
        var dateH = dc.getFontHeight(dateFont);
        var dateY = sy + dateH / 2 + 2;
        dc.drawText(blockCx, dateY, dateFont, dateStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var hour = clock.hour;
        if (!is24) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var timeStr = (is24 ? hour.format("%02d") : hour.format("%d")) + ":" + clock.min.format("%02d");
        // Largest number font that fits beside the circle. Measured with "00:00" so the
        // size doesn't jump around as the digits change.
        var fonts = [Graphics.FONT_NUMBER_THAI_HOT, Graphics.FONT_NUMBER_HOT,
                     Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD];
        var timeFont = Graphics.FONT_NUMBER_MILD;
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getTextWidthInPixels("00:00", fonts[i]) <= blockR - blockL) {
                timeFont = fonts[i];
                break;
            }
        }
        var timeH = dc.getFontHeight(timeFont);
        // Number fonts have ~6px of empty space above the digits; tuck the time up under the date.
        var timeY = dateY + dateH / 2 + timeH / 2 - 6;
        dc.drawText(blockCx, timeY, timeFont, timeStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // --- three data rows, evenly spread over the rest of the screen, in two columns
        var areaTop = timeY + timeH / 2 - 2;
        if (areaTop < sy + sh) {
            areaTop = sy + sh;
        }
        var areaBot = h - 10;
        var pitch = (areaBot - areaTop) / 3;
        var colL = (w * 0.27).toNumber();
        var colR = (w * 0.73).toNumber();
        var cellW = w / 2 - 6;        // max width of one cell
        var cellWBottom = w / 2 - 14; // bottom row: the screen's corners are cut off

        var info = ActivityMonitor.getInfo();
        var steps = (info.steps == null) ? "--" : info.steps.format("%d");
        var batt = batteryText();
        var sun = sunTimes(now);

        var y = areaTop + pitch / 2;
        drawCell(dc, colL, y, cellW, ICON_STEPS, steps);
        drawCell(dc, colR, y, cellW, ICON_BATTERY, batt);
        y += pitch;
        drawCell(dc, colL, y, cellW, ICON_SUNRISE, formatTime(sun[0], is24));
        drawCell(dc, colR, y, cellW, ICON_SUNSET, formatTime(sun[1], is24));
        y += pitch;
        drawCell(dc, colL, y, cellWBottom, ICON_NOTIFY, settings.notificationCount.format("%d"));
        drawCell(dc, colR, y, cellWBottom, ICON_ELEVATION, elevationText(settings));
    }

    // Draw "[icon] text" centered on (cx, y), in the boldest font that fits maxW.
    hidden function drawCell(dc as Dc, cx as Number, y as Number, maxW as Number,
                             icon as Number, text as String) as Void {
        var font = Graphics.FONT_MEDIUM;
        if (ICON_W + ICON_GAP + dc.getTextWidthInPixels(text, font) > maxW) {
            font = Graphics.FONT_SMALL;
        }
        if (ICON_W + ICON_GAP + dc.getTextWidthInPixels(text, font) > maxW) {
            font = Graphics.FONT_TINY;
        }
        var cw = ICON_W + ICON_GAP + dc.getTextWidthInPixels(text, font);
        var x = cx - cw / 2;
        drawIcon(dc, icon, x, y);
        dc.drawText(x + ICON_W + ICON_GAP, y, font, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Icons are ICON_W (15) px wide, ~15 px tall, vertically centered on cy. 2px strokes.
    hidden function drawIcon(dc as Dc, icon as Number, x as Number, cy as Number) as Void {
        var fg = (_bg == Graphics.COLOR_WHITE) ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
        dc.setPenWidth(2);
        if (icon == ICON_STEPS) {
            // two shoe prints, offset like a stride (sole + heel each)
            dc.fillEllipse(x + 4, cy, 3, 4);
            dc.fillEllipse(x + 4, cy + 6, 2, 1);
            dc.fillEllipse(x + 11, cy - 4, 3, 4);
            dc.fillEllipse(x + 11, cy + 2, 2, 1);
        } else if (icon == ICON_BATTERY) {
            dc.drawRectangle(x + 1, cy - 5, 12, 11);
            dc.fillRectangle(x + 13, cy - 2, 2, 5);
            var pct = System.getSystemStats().battery;
            dc.fillRectangle(x + 3, cy - 3, ((pct * 8) / 100).toNumber(), 7);
        } else if (icon == ICON_SUNRISE || icon == ICON_SUNSET) {
            // half sun sitting on the horizon, arrow above it
            dc.fillCircle(x + 7, cy + 6, 5);
            dc.setColor(_bg, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - 1, cy + 7, 17, 7);
            dc.setColor(fg, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, cy + 6, 15, 2);
            dc.drawLine(x + 7, cy - 8, x + 7, cy - 1);
            if (icon == ICON_SUNRISE) {
                dc.drawLine(x + 3, cy - 4, x + 7, cy - 8);
                dc.drawLine(x + 7, cy - 8, x + 11, cy - 4);
            } else {
                dc.drawLine(x + 3, cy - 5, x + 7, cy - 1);
                dc.drawLine(x + 7, cy - 1, x + 11, cy - 5);
            }
        } else if (icon == ICON_ELEVATION) {
            // two peaks
            dc.fillPolygon([[x, cy + 7], [x + 6, cy - 6], [x + 12, cy + 7]]);
            dc.fillPolygon([[x + 7, cy + 7], [x + 11, cy - 1], [x + 15, cy + 7]]);
        } else if (icon == ICON_NOTIFY) {
            // envelope
            dc.drawRectangle(x + 1, cy - 5, 14, 11);
            dc.drawLine(x + 1, cy - 4, x + 8, cy + 1);
            dc.drawLine(x + 8, cy + 1, x + 14, cy - 4);
        }
        dc.setPenWidth(1);
    }

    hidden function formatTime(unix as Number?, is24 as Boolean) as String {
        if (unix == null) {
            return "--:--";
        }
        var t = Gregorian.info(new Time.Moment(unix), Time.FORMAT_SHORT);
        return hm(t.hour, t.min, is24);
    }

    hidden function hm(hour as Number, min as Number, is24 as Boolean) as String {
        if (is24) {
            return hour.format("%02d") + ":" + min.format("%02d");
        }
        var suffix = (hour < 12) ? "a" : "p";
        hour = hour % 12;
        if (hour == 0) {
            hour = 12;
        }
        return hour.format("%d") + ":" + min.format("%02d") + suffix;
    }

    // Percent, or the watch's own days-remaining estimate (API 3.3+; falls back to percent).
    hidden function batteryText() as String {
        var stats = System.getSystemStats();
        if (_battDays && (stats has :batteryInDays) && stats.batteryInDays != null) {
            return stats.batteryInDays.toNumber().format("%d") + "d";
        }
        return stats.battery.format("%d") + "%";
    }

    // ----------------------------------------------------------- elevation

    hidden function elevationText(settings as System.DeviceSettings) as String {
        var alt = null;
        var ai = Activity.getActivityInfo();
        if (ai != null && ai.altitude != null) {
            alt = ai.altitude;
        } else if ((Toybox has :SensorHistory) && (SensorHistory has :getElevationHistory)) {
            var s = SensorHistory.getElevationHistory({:period => 1}).next();
            if (s != null && s.data != null) {
                alt = s.data;
            }
        }
        if (alt == null) {
            return "--";
        }
        if (settings.elevationUnits == System.UNIT_STATUTE) {
            return (alt * 3.28084).toNumber().format("%d") + "ft";
        }
        return alt.toNumber().format("%d") + "m";
    }

    // ----------------------------------------------------------- second TZ

    hidden function drawSecondTz(dc as Dc, now as Time.Moment, clock as System.ClockTime, is24 as Boolean,
                                 cx as Number, cy as Number, size as Number) as Void {
        var nowSec = now.value();
        // Refresh every 15 min and on the hour (catches DST switches promptly).
        if (_tzComputedAt < 0 || nowSec - _tzComputedAt >= 900 || clock.min == 0) {
            _tzOffsetSec = computeTzOffset(now);
            _tzComputedAt = nowSec;
        }
        var tz = Gregorian.utcInfo(now.add(new Time.Duration(_tzOffsetSec)), Time.FORMAT_SHORT);

        var label = tzLabel();
        // Follows the watch's 12/24h setting; am/pm suffix doesn't fit in the circle.
        var tzHour = tz.hour;
        if (!is24) {
            tzHour = tzHour % 12;
            if (tzHour == 0) {
                tzHour = 12;
            }
        }
        var timeStr = (is24 ? tzHour.format("%02d") : tzHour.format("%d")) + ":" + tz.min.format("%02d");

        var maxW = size - 12;
        var timeFont = Graphics.FONT_SMALL;
        if (dc.getTextWidthInPixels(timeStr, timeFont) > maxW) {
            timeFont = Graphics.FONT_TINY;
        }
        if (dc.getTextWidthInPixels(timeStr, timeFont) > maxW) {
            timeFont = Graphics.FONT_XTINY;
        }
        var labelFont = Graphics.FONT_XTINY;
        var labelMaxW = size - 10; // ~44px: usable chord of the circle at the label row
        // Shorten to fit: "UTC+5:30" -> "+5:30".
        if (dc.getTextWidthInPixels(label, labelFont) > labelMaxW && label.find("UTC") == 0) {
            label = label.substring(3, label.length());
        }
        var lh = dc.getFontHeight(labelFont);
        var th = dc.getFontHeight(timeFont);
        // Glyphs sit low in their font boxes, so shift the block up to look centered in the circle.
        var top = cy - (lh + th) / 2 - 2;
        dc.drawText(cx, top + lh / 2, labelFont, label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx, top + lh + th / 2 - 2, timeFont, timeStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function computeTzOffset(now as Time.Moment) as Number {
        if (_city == 0) {
            return (_customOffsetHrs * 3600).toNumber();
        }
        var c = _cities[_city] as Array;
        if (c[1] == null) {
            return 0; // UTC
        }
        if (Gregorian has :localMoment) {
            try {
                var where = new Position.Location({
                    :latitude => c[1],
                    :longitude => c[2],
                    :format => :degrees
                });
                // Uses the watch's own time-zone database, so DST is handled.
                return Gregorian.localMoment(where, now).getOffset();
            } catch (e) {
                // fall through to fixed standard offset
            }
        }
        return (c[3] as Number) * 60;
    }

    hidden function tzLabel() as String {
        if (!_label.equals("")) {
            return _label;
        }
        if (_city == 0) {
            var mins = (_customOffsetHrs * 60).toNumber();
            var sign = mins < 0 ? "-" : "+";
            mins = mins.abs();
            var str = "UTC" + sign + (mins / 60).format("%d");
            if (mins % 60 != 0) {
                str += ":" + (mins % 60).format("%02d");
            }
            return str;
        }
        return (_cities[_city] as Array)[0] as String;
    }

    // ------------------------------------------------------- sunrise/sunset

    // Best known position: live activity fix, else last fix the watch has, else last one we saved.
    hidden function lastLocation() as Array? {
        var pos = null;
        var ai = Activity.getActivityInfo();
        if (ai != null && ai.currentLocation != null) {
            pos = ai.currentLocation;
        } else {
            var pi = Position.getInfo();
            if (pi != null && pi.position != null && pi.accuracy != Position.QUALITY_NOT_AVAILABLE) {
                pos = pi.position;
            }
        }
        if (pos != null) {
            var deg = pos.toDegrees();
            // (0,0) is what some devices report when they have never had a fix.
            if (deg[0] != 0.0 || deg[1] != 0.0) {
                // Only write to flash when the fix actually moves (~100 m), not every minute.
                var lat = deg[0].toFloat();
                var lon = deg[1].toFloat();
                if (_savedLoc == null || (lat - _savedLoc[0]).abs() > 0.001 || (lon - _savedLoc[1]).abs() > 0.001) {
                    _savedLoc = [lat, lon];
                    Application.Storage.setValue("lastLoc", _savedLoc);
                }
                return deg;
            }
        }
        if (_savedLoc == null) {
            _savedLoc = Application.Storage.getValue("lastLoc") as Array?;
        }
        return _savedLoc;
    }

    hidden function sunTimes(now as Time.Moment) as Array {
        var loc = lastLocation();
        if (loc == null) {
            return [null, null];
        }
        var today = Time.today();
        // Round location so tiny GPS jitter doesn't force recomputation.
        var key = today.value().toString() + "/" + (loc[0] * 10).toNumber() + "/" + (loc[1] * 10).toNumber();
        if (!key.equals(_sunKey)) {
            _sun = computeSun(today.value() + 12 * 3600, loc[0].toDouble(), loc[1].toDouble());
            _sunKey = key;
        }
        return _sun;
    }

    // Sunrise equation (NOAA-style, ~1 min accuracy). Returns [rise, set] unix seconds;
    // nulls during polar day/night.
    hidden function computeSun(localNoonUnix as Number, lat as Double, lon as Double) as Array {
        var rad = Math.PI / 180.0d;
        var jd = localNoonUnix.toDouble() / 86400.0d + 2440587.5d;
        var n = Math.round(jd - 2451545.0d + 0.0008d);
        var jStar = n - lon / 360.0d;
        var m = (357.5291d + 0.98560028d * jStar);
        m = m - 360.0d * Math.floor(m / 360.0d);
        var mr = m * rad;
        var c = 1.9148d * Math.sin(mr) + 0.02d * Math.sin(2 * mr) + 0.0003d * Math.sin(3 * mr);
        var lambda = m + c + 180.0d + 102.9372d;
        lambda = lambda - 360.0d * Math.floor(lambda / 360.0d);
        var lr = lambda * rad;
        var jTransit = 2451545.0d + jStar + 0.0053d * Math.sin(mr) - 0.0069d * Math.sin(2 * lr);
        var sinDec = Math.sin(lr) * Math.sin(23.4397d * rad);
        var cosDec = Math.sqrt(1.0d - sinDec * sinDec);
        var cosW = (Math.sin(-0.833d * rad) - Math.sin(lat * rad) * sinDec) / (Math.cos(lat * rad) * cosDec);
        if (cosW > 1.0d || cosW < -1.0d) {
            return [null, null];
        }
        var w0 = Math.acos(cosW) / rad;
        var rise = (jTransit - w0 / 360.0d - 2440587.5d) * 86400.0d;
        var set = (jTransit + w0 / 360.0d - 2440587.5d) * 86400.0d;
        return [rise.toNumber(), set.toNumber()];
    }
}
