// Screensaver: black on every monitor with a slowly drifting clock; any key,
// click or mouse move ends it. Start with `quickshell ipc call screensaver start`
// (the power panel's Screensaver row does this). It hides the desktop but does not lock it.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
  id: root
  property bool active: false

  IpcHandler {
    target: "screensaver"
    function start(): void { root.active = true }
  }

  SystemClock { id: clock; precision: SystemClock.Minutes }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: win
      required property ShellScreen modelData
      screen: modelData
      visible: root.active

      anchors { top: true; bottom: true; left: true; right: true }
      color: "black"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "screensaver"
      WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      // The window appearing under the pointer reports motion; ignore input briefly.
      Timer { id: grace; interval: 600; running: win.visible }

      function stop() { if (!grace.running) root.active = false }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        onPositionChanged: win.stop()
        onPressed: win.stop()
        onWheel: win.stop()
      }

      Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: win.stop()
      }

      Text {
        id: time
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Theme.accent
        opacity: 0.6
        font { family: Theme.font; pixelSize: 96 }
        Behavior on x { NumberAnimation { duration: 4000; easing.type: Easing.InOutSine } }
        Behavior on y { NumberAnimation { duration: 4000; easing.type: Easing.InOutSine } }
      }

      Timer {
        interval: 6000
        repeat: true
        triggeredOnStart: true
        running: win.visible
        onTriggered: {
          time.x = Math.random() * (win.width - time.width)
          time.y = Math.random() * (win.height - time.height)
        }
      }
    }
  }
}
