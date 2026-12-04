// Lesson 11: launching programs. execDetached starts a process that outlives
// the bar, like Omarchy's menu button: left click toggles the launcher (same as
// Alt+Space), right click opens a terminal.
import Quickshell
import QtQuick
import ".."

BarText {
  text: "󰀻"
  color: menuMouse.containsMouse ? Theme.accent : Theme.fg

  MouseArea {
    id: menuMouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: mouse => Quickshell.execDetached(mouse.button === Qt.RightButton
      ? ["foot"]
      : ["quickshell", "ipc", "call", "launcher", "toggle"])
  }
}
