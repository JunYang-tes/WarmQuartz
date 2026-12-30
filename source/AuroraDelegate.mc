import Toybox.WatchUi;

// Receives system notifications about the watch face, most importantly the
// partial-update power budget. When the budget is exceeded the system stops
// calling onPartialUpdate(), so we stop drawing seconds entirely until the
// next full update.
class AuroraDelegate extends WatchUi.WatchFaceDelegate {

    private var _view as AuroraView;

    function initialize(view as AuroraView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    // The partial-update power budget was exceeded. Turn off partial updates
    // in the view; the seconds display will be hidden on the next redraw.
    function onPowerBudgetExceeded(powerInfo as WatchFacePowerInfo) as Void {
        _view.turnPartialUpdatesOff();
    }
}
