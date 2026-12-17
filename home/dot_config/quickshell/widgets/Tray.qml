// Lesson 10: the system tray (Slack, Discord...).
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

  // Themed icons the theme lacks (e.g. update-notifier's
  // system-software-update-symbolic, not in Adwaita) would draw as a missing
  // texture: try the non-symbolic name, then a generic icon.
  function iconFor(src) {
    const m = /^image:\/\/icon\/([^?]+)/.exec(src)
    if (!m || Quickshell.iconPath(m[1], true)) return src
    return Quickshell.iconPath(m[1].replace(/-symbolic$/, ""), true)
        || Quickshell.iconPath("application-x-executable")
  }

  Repeater {
    model: SystemTray.items

    IconImage {
      required property SystemTrayItem modelData
      anchors.verticalCenter: parent.verticalCenter
      implicitSize: 16
      source: root.iconFor(modelData.icon)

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
