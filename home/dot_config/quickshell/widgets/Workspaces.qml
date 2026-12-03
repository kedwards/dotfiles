// Lesson 5: binding to a built-in service. Hyprland.workspaces is a live
// model: the Repeater adds and removes dots by itself, no polling.
// Left click focuses a workspace, scrolling moves to the next or previous one.
import Quickshell.Hyprland
import QtQuick
import ".."

Row {
  spacing: 8

  Repeater {
    model: Hyprland.workspaces

    BarText {
      required property HyprlandWorkspace modelData
      visible: modelData.id > 0 // hide special (scratchpad) workspaces
      text: modelData.id
      font.bold: true
      color: modelData.urgent ? Theme.urgent
           : Hyprland.focusedWorkspace === modelData ? Theme.accent
           : Theme.dim

      MouseArea {
        anchors.fill: parent
        onClicked: parent.modelData.activate()
      }
    }
  }

  WheelHandler {
    onWheel: event => Hyprland.dispatch(event.angleDelta.y > 0 ? "workspace e-1" : "workspace e+1")
  }
}
