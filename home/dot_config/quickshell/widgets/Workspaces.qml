// Lesson 5: binding to a built-in service. Hyprland.workspaces is a live
// model, so the list below recomputes by itself, no polling.
// Like Omarchy, slots 1..fixed always show (empty ones dimmed), plus any
// higher workspace that exists. Click focuses one, scrolling steps through them.
import Quickshell.Hyprland
import QtQuick
import ".."

Row {
  id: root
  spacing: 8

  readonly property int fixed: 3

  // Ids to draw: 1..fixed, then any existing workspace above that (specials are < 0).
  readonly property var ids: {
    const ids = Array.from({ length: fixed }, (_, i) => i + 1)
    for (const ws of Hyprland.workspaces.values)
      if (ws.id > fixed) ids.push(ws.id)
    return ids.sort((a, b) => a - b)
  }

  // A Lua-configured Hyprland only accepts Lua expressions from dispatch.
  function focus(target) {
    Hyprland.dispatch(`hl.dsp.focus({ workspace = "${target}" })`)
  }

  Repeater {
    model: root.ids

    BarText {
      required property int modelData
      readonly property var ws: Hyprland.workspaces.values.find(w => w.id === modelData) ?? null

      text: modelData
      font.bold: true
      color: ws?.urgent ? Theme.urgent
           : Hyprland.focusedWorkspace?.id === modelData ? Theme.accent
           : ws ? Theme.fg
           : Theme.dim

      MouseArea {
        anchors.fill: parent
        onClicked: root.focus(parent.modelData)
      }
    }
  }

  WheelHandler {
    // Step through the drawn slots (empty ones too), wrapping at the ends.
    onWheel: event => {
      const i = root.ids.indexOf(Hyprland.focusedWorkspace?.id ?? root.ids[0])
      const step = event.angleDelta.y > 0 ? -1 : 1
      root.focus(root.ids[(i + step + root.ids.length) % root.ids.length])
    }
  }
}
