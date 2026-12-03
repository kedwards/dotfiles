// Lesson 10: the system tray (1Password, Slack, Discord, nm-applet...).
// Left click activates the app; right click opens the app's own menu,
// attached to the bar window.
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

Row {
  id: root
  required property var bar
  spacing: 8

  Repeater {
    model: SystemTray.items

    IconImage {
      required property SystemTrayItem modelData
      anchors.verticalCenter: parent.verticalCenter
      implicitSize: 16
      source: modelData.icon

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
          const item = parent.modelData
          if (mouse.button === Qt.LeftButton && !item.onlyMenu) {
            item.activate()
          } else if (item.hasMenu) {
            const p = parent.mapToItem(null, 0, parent.height)
            item.display(root.bar, p.x, p.y + 4)
          }
        }
      }
    }
  }
}
