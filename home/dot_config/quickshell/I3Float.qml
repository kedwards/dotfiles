// i3 only: float, size and place a Quickshell FloatingWindow once it maps.
// Quickshell windows carry no WM_CLASS on X11, so the window is found by its
// (unique) title. i3's for_window rule (conf.d/50-apps.conf) already floats
// `qs-*` titles at map time, so there is no tiled flash; this sets the size
// and position, which depend on the bar and button.
// center: true centres it on the focused output instead of using x/y.
import Quickshell.Io
import QtQuick

Item {
  id: place
  property string title
  property int w
  property int h
  property int x0
  property int y0
  property bool center: false

  // Run after the window maps; i3-msg fails ("No window matches") until it has.
  function run() {
    tries = 0
    proc.running = false
    retry.restart()
  }

  property int tries: 0
  Timer {
    id: retry
    interval: 30
    onTriggered: {
      place.tries++
      proc.command = ["i3-msg", `[title="^${place.title}$"] floating enable, border none, resize set ${place.w} ${place.h}, `
        + (place.center ? "move position center" : `move absolute position ${place.x0} ${place.y0}`)]
      proc.running = true
    }
  }
  Process {
    id: proc
    onExited: code => { if (code !== 0 && place.tries < 20) retry.restart() }
  }
}
