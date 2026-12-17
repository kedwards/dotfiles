// Lesson 5: binding to a built-in service. Wm.workspaces is live, so the list
// below recomputes by itself, no polling.
// Like i3's bar, each monitor's bar shows only the workspaces on that monitor.
// Click focuses one, scrolling steps through them.
import QtQuick
import ".."

Row {
  id: root
  required property var bar
  spacing: 8

  readonly property var list: Wm.workspaces.filter(w => w.monitorName === bar.screen?.name)

  Repeater {
    model: root.list

    BarText {
      required property var modelData

      text: modelData.label
      font.bold: true
      color: modelData.urgent ? Theme.urgent
           : modelData.focused ? Theme.accent
           : modelData.visible ? Theme.fg
           : Theme.dim

      MouseArea {
        anchors.fill: parent
        onClicked: Wm.goToWorkspace(parent.modelData.key)
      }
    }
  }

  WheelHandler {
    // Step through this monitor's workspaces, wrapping at the ends. The
    // active one here is the focused one, or the one shown if focus is elsewhere.
    onWheel: event => {
      const keys = root.list.map(w => w.key)
      if (keys.length === 0) return
      const shown = root.list.find(w => w.focused) ?? root.list.find(w => w.visible) ?? root.list[0]
      const step = event.angleDelta.y > 0 ? -1 : 1
      Wm.goToWorkspace(keys[(keys.indexOf(shown.key) + step + keys.length) % keys.length])
    }
  }
}
