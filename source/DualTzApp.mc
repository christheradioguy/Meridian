import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class DualTzApp extends Application.AppBase {
    hidden var _view as DualTzView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        _view = new DualTzView();
        return [_view];
    }

    // On-watch settings (Watch Face menu > Customize).
    function getSettingsView() {
        return [new SettingsMenu(), new SettingsMenuDelegate()];
    }

    // Called when settings are changed from Garmin Connect / Express (and by the on-watch menu).
    function onSettingsChanged() as Void {
        if (_view != null) {
            _view.loadSettings();
        }
        WatchUi.requestUpdate();
    }
}
