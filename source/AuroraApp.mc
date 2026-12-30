import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Aurora Face — application entry point.
//
// A watch face app is an Application.AppBase subclass that returns the watch
// face view (and optionally a delegate) from getInitialView().
class AuroraApp extends Application.AppBase {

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
        WatchUi.requestUpdate();
    }

    // Return the watch face view. On devices with WatchFaceDelegate support we
    // also return a delegate so we can react to partial-update power limits.
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new AuroraView();
        if (WatchUi has :WatchFaceDelegate) {
            var delegate = new AuroraDelegate(view);
            return [view, delegate];
        }
        return [view];
    }
}

// Convenience accessor for settings values (used by the view).
function getApp() as AuroraApp {
    return Application.getApp() as AuroraApp;
}
