import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

ShellRoot {
  SystemClock { id: clock; precision: SystemClock.Minutes }
  PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property ShellScreen modelData
      screen: modelData
      anchors { top: true; left: true; right: true }
      implicitHeight: 28
      color: "#1a1b26"

      RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
        spacing: 10

        Repeater {
          model: Hyprland.workspaces
          delegate: Text {
            required property HyprlandWorkspace modelData
            visible: modelData.id > 0
            text: modelData.id
            color: Hyprland.focusedWorkspace === modelData ? "#7aa2f7" : "#565f89"
            font { family: "JetBrains Mono"; pixelSize: 14; bold: true }
            MouseArea { anchors.fill: parent; onClicked: parent.modelData.activate() }
          }
        }

        Item { Layout.fillWidth: true }

        Text {
          readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
          visible: audio !== null
          text: audio ? (audio.muted ? "vol muted" : "vol " + Math.round(audio.volume * 100) + "%") : ""
          color: "#c0caf5"
          font { family: "JetBrains Mono"; pixelSize: 13 }
        }

        Text {
          text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
          color: "#c0caf5"
          font { family: "JetBrains Mono"; pixelSize: 13 }
        }
      }
    }
  }
}
