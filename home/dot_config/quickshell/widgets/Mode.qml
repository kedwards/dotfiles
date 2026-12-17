// The active i3 binding mode (e.g. "resize") or Hyprland submap; hidden in
// the default one, so the bar only changes while a mode is on.
import QtQuick
import ".."

BarText {
  visible: Wm.mode !== ""
  text: Wm.mode
  font.bold: true
  color: Theme.warn
}
