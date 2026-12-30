import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// WarmQuartz — application entry point.
//
// A watch face app is an Application.AppBase subclass that returns the watch
// face view (and optionally a delegate) from getInitialView().
class WarmQuartzApp extends Application.AppBase {

    private var _view as WarmQuartzView? = null;

    function initialize() {
        AppBase.initialize();
    }

    // Called when the watch face becomes active.
    function onStart(state as Dictionary?) as Void {
    }

    // Called when the watch face is no longer active.
    function onStop(state as Dictionary?) as Void {
    }

    // Called when the user changes a setting. Redraw immediately so changes
    // are visible without waiting for the next minute tick.
    function onSettingsChanged() as Void {
        if (_view != null) {
            (_view as WarmQuartzView).reloadSettings();
        }
        WatchUi.requestUpdate();
    }

    // Return the watch face view. On devices with WatchFaceDelegate support we
    // also return a delegate so we can react to partial-update power limits.
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new WarmQuartzView();
        _view = view;
        if (WatchUi has :WatchFaceDelegate) {
            var delegate = new WarmQuartzDelegate(view);
            return [view, delegate];
        }
        return [view];
    }
}
