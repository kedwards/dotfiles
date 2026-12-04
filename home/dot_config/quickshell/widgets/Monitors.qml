// Lesson 13: a panel = button + popup + Repeater. Bluetooth and Wi-Fi share the
// shape; only the model changes. Styled after Omarchy's monitor panel
// (reference/omarchy/shell/plugins/panels/monitor/Panel.qml).
// Hyprland.monitors is live, but refresh rate lives only in lastIpcObject
// (raw `hyprctl monitors -j`), filled in by refreshMonitors() — so we refresh
// each time the popup opens.
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import ".."

PanelButton {
  id: root
  required property var bar

  readonly property var scales: [1, 1.25, 1.5, 2]

  icon: "󰍹"
  onClicked: {
    if (!popup.visible) Hyprland.refreshMonitors()
    popup.visible = !popup.visible
  }

  // dispatch only takes hl.dsp.* actions; config calls like hl.monitor go
  // through `hyprctl eval`. Passing only output + scale keeps mode and position.
  // Close first: the rescale moves the bar, and the popup would jump with it.
  function setScale(m, s) {
    popup.visible = false
    setScaleProc.command = ["hyprctl", "eval", `hl.monitor({ output = "${m.name}", scale = ${s} })`]
    setScaleProc.running = true
  }

  // Hyprland sends no event for a scale change, so re-read monitors when done.
  Process {
    id: setScaleProc
    onExited: Hyprland.refreshMonitors()
  }

  PanelPopup {
    id: popup
    bar: root.bar
    button: root

    Repeater {
      model: Hyprland.monitors.values

      Column {
        id: mon
        required property var modelData
        required property int index
        readonly property var hz: modelData.lastIpcObject.refreshRate

        width: parent.width
        spacing: 12

        Rectangle { visible: mon.index > 0; width: parent.width; height: 1; color: Theme.line }

        PanelHero {
          icon: "󰍹"
          iconColor: Hyprland.focusedMonitor === mon.modelData ? Theme.accent : Theme.fg
          title: mon.modelData.description || mon.modelData.name
          subtitle: [mon.modelData.name, `${mon.modelData.width}×${mon.modelData.height}`,
                     mon.hz ? `${Math.round(mon.hz)}Hz` : ""].filter(s => s).join(" · ")
        }

        Rectangle { width: parent.width; height: 1; color: Theme.line }

        Column {
          spacing: 6
          BarText {
            text: "Scale"
            color: Theme.dim
            font { pixelSize: Theme.fontSize - 2; bold: true }
          }
          Row {
            spacing: 6
            Repeater {
              model: root.scales

              // Omarchy's pill: faint fill, brighter on hover, solid when active.
              Rectangle {
                id: pill
                required property real modelData
                readonly property bool active: mon.modelData.scale === modelData
                implicitWidth: label.implicitWidth + 20
                implicitHeight: label.implicitHeight + 12
                color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b,
                               active ? 0.18 : pillArea.containsMouse ? 0.08 : 0.04)
                border { width: 1; color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, active ? 1 : 0.4) }

                BarText {
                  id: label
                  anchors.centerIn: parent
                  text: `${pill.modelData}x`
                  font.pixelSize: Theme.fontSize - 2
                }
                MouseArea {
                  id: pillArea
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.setScale(mon.modelData, pill.modelData)
                }
              }
            }
          }
        }
      }
    }
  }
}
