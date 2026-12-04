// Lesson 13: a panel = button + popup + Repeater. The same shape will serve
// Bluetooth and Wi-Fi; only the model changes. Styled after Omarchy's monitor
// panel (reference/omarchy/shell/plugins/panels/monitor/Panel.qml): accent
// frame, hero header (big glyph, title, dim caps specs), a thin separator,
// then a section header over a row of scale pills.
// Hyprland.monitors is live, but refresh rate lives only in lastIpcObject
// (raw `hyprctl monitors -j`), filled in by refreshMonitors() — so we refresh
// each time the popup opens.
import Quickshell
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

  PopupWindow {
    id: popup
    anchor.window: root.bar
    // Right edge of the popup lines up with the button's right edge.
    anchor.rect.x: root.mapToItem(null, root.width, 0).x - width
    anchor.rect.y: root.bar.height + 4
    implicitWidth: frame.implicitWidth
    implicitHeight: frame.implicitHeight
    color: "transparent"

    Rectangle {
      id: frame
      readonly property int pad: 14
      implicitWidth: list.width + pad * 2
      implicitHeight: list.implicitHeight + pad * 2
      color: Theme.bg
      border { width: 2; color: Theme.accent }

      Column {
        id: list
        x: frame.pad
        y: frame.pad
        width: 380
        spacing: 14

        Repeater {
          model: Hyprland.monitors.values

          Column {
            id: mon
            required property var modelData
            required property int index
            readonly property var hz: modelData.lastIpcObject.refreshRate

            width: list.width
            spacing: 12

            Rectangle { // separator between monitors
              visible: mon.index > 0
              width: parent.width; height: 1
              color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12)
            }

            // Hero: big glyph, then title over a dim caps spec line.
            Row {
              spacing: 14
              BarText {
                text: "󰍹"
                font.pixelSize: 24
                anchors.verticalCenter: parent.verticalCenter
                color: Hyprland.focusedMonitor === mon.modelData ? Theme.accent : Theme.fg
              }
              Column {
                spacing: 2
                anchors.verticalCenter: parent.verticalCenter
                BarText {
                  width: list.width - 60
                  elide: Text.ElideRight
                  text: mon.modelData.description || mon.modelData.name
                  font { pixelSize: Theme.fontSize + 1; bold: true }
                }
                BarText {
                  text: [mon.modelData.name, `${mon.modelData.width}×${mon.modelData.height}`,
                         mon.hz ? `${Math.round(mon.hz)}Hz` : ""].filter(s => s).join(" · ").toUpperCase()
                  color: Theme.dim
                  font { pixelSize: Theme.fontSize - 2; bold: true; letterSpacing: 1.2 }
                }
              }
            }

            Rectangle {
              width: parent.width; height: 1
              color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12)
            }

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
  }
}
