import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// On-watch settings: hold MENU > Watch Face > Meridian > Customize.
//   Time zone      -> city list (first entry: Custom UTC offset -> offset list)
//   Dark background (toggle)
//   Battery in days (toggle)

module TzSettings {
    // Custom offsets offered on the watch, in hours.
    function offsets() as Array<Float> {
        var list = [] as Array<Float>;
        for (var i = -24; i <= 28; i++) {
            list.add(i / 2.0);
        }
        list.add(5.75);  // Nepal
        list.add(8.75);  // Eucla
        list.add(12.75); // Chatham
        return list;
    }

    function offsetName(hrs as Float) as String {
        var mins = (hrs * 60).toNumber();
        var sign = mins < 0 ? "-" : "+";
        mins = mins.abs();
        var s = "UTC" + sign + (mins / 60).format("%d");
        if (mins % 60 != 0) {
            s += ":" + (mins % 60).format("%02d");
        }
        return s;
    }

    function currentCity() as Number {
        var c = Application.Properties.getValue("TzCity");
        return (c instanceof Number) ? c : 1;
    }

    function currentOffset() as Float {
        var o = Application.Properties.getValue("TzOffset");
        return (o instanceof Number || o instanceof Float || o instanceof Double) ? o.toFloat() : 0.0;
    }

    function describe() as String {
        var city = currentCity();
        if (city == 0) {
            return offsetName(currentOffset());
        }
        var t = Cities.table();
        return (city > 0 && city < t.size()) ? (t[city] as Array)[4] as String : "UTC";
    }

    function applyChange() as Void {
        // A label typed in the phone settings would mask the new city, so clear it.
        Application.Properties.setValue("TzLabel", "");
        (Application.getApp() as DualTzApp).onSettingsChanged();
    }
}

// ---- top-level menu

class SettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Meridian"});
        addItem(new WatchUi.MenuItem("Time zone", TzSettings.describe(), :tz, null));
        var dark = Application.Properties.getValue("Dark");
        addItem(new WatchUi.ToggleMenuItem("Dark background", null, :dark,
            (dark instanceof Boolean) ? dark : false, null));
        var bd = Application.Properties.getValue("BattDays");
        addItem(new WatchUi.ToggleMenuItem("Battery in days", {:enabled => "Days left", :disabled => "Percent"},
            :battDays, (bd instanceof Boolean) ? bd : false, null));
    }
}

class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :tz) {
            WatchUi.pushView(new CityMenu(), new CityMenuDelegate(item), WatchUi.SLIDE_LEFT);
        } else if (id == :dark || id == :battDays) {
            Application.Properties.setValue(id == :dark ? "Dark" : "BattDays",
                (item as WatchUi.ToggleMenuItem).isEnabled());
            (Application.getApp() as DualTzApp).onSettingsChanged();
        }
    }
}

// ---- city list

class CityMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Time zone"});
        var t = Cities.table();
        addItem(new WatchUi.MenuItem("Custom offset", TzSettings.offsetName(TzSettings.currentOffset()), 0, null));
        for (var i = 1; i < t.size(); i++) {
            var c = t[i] as Array;
            addItem(new WatchUi.MenuItem(c[4] as String, c[0] as String, i, null));
        }
        var cur = TzSettings.currentCity();
        if (cur >= 0 && cur < t.size()) {
            setFocus(cur);
        }
    }
}

class CityMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _parentItem as WatchUi.MenuItem;

    function initialize(parentItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _parentItem = parentItem;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var idx = item.getId() as Number;
        if (idx == 0) {
            WatchUi.pushView(new OffsetMenu(), new OffsetMenuDelegate(_parentItem), WatchUi.SLIDE_LEFT);
            return;
        }
        Application.Properties.setValue("TzCity", idx);
        TzSettings.applyChange();
        _parentItem.setSubLabel(TzSettings.describe());
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// ---- custom offset list

class OffsetMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "UTC offset"});
        var offs = TzSettings.offsets();
        var cur = TzSettings.currentOffset();
        var focus = 24; // UTC+0
        for (var i = 0; i < offs.size(); i++) {
            addItem(new WatchUi.MenuItem(TzSettings.offsetName(offs[i]), null, i, null));
            if (offs[i] == cur) {
                focus = i;
            }
        }
        setFocus(focus);
    }
}

class OffsetMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _parentItem as WatchUi.MenuItem;

    function initialize(parentItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _parentItem = parentItem;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var offs = TzSettings.offsets();
        Application.Properties.setValue("TzCity", 0);
        Application.Properties.setValue("TzOffset", offs[item.getId() as Number]);
        TzSettings.applyChange();
        _parentItem.setSubLabel(TzSettings.describe());
        // Back out of both the offset list and the city list.
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
