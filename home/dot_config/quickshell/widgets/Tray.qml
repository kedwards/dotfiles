// Lesson 10: the system tray (Slack, Discord...).
// Left click activates the app; right click opens the app's own menu,
// attached to the bar window. Hovering shows a tooltip.
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import ".."

Row {
  id: root
  required property var bar
  spacing: 8

  // Ubuntu's update-notifier items have no tooltip and do nothing on left
  // click; their menu holds the status ("There are 52 updates available") and
  // the actions. Their tooltip says what they are and what (if anything) to do,
  // plus the menu's first line when it carries the status; left click opens the menu.
  readonly property var known: ({
    "software-update-available": {
      title: "Software updates", statusFromMenu: true,
      hint: "Click: Install Now / Show Updates · or run: sudo apt upgrade"
    },
    "livepatch": {
      title: "Canonical Livepatch", statusFromMenu: false,
      hint: "Kernel security fixes applied without a reboot. Nothing to do · click for settings"
    },
    "unattended-upgrade": {
      title: "Automatic security updates", statusFromMenu: true,
      hint: "Nothing to do; this clears when the upgrade finishes"
    }
  })

  // Themed icons the theme lacks (e.g. update-notifier's
  // system-software-update-symbolic, not in Adwaita) would draw as a missing
  // texture: try the non-symbolic name, then a generic icon.
  function iconFor(src) {
    const m = /^image:\/\/icon\/([^?]+)/.exec(src)
    if (!m || Quickshell.iconPath(m[1], true)) return src
    return Quickshell.iconPath(m[1].replace(/-symbolic$/, ""), true)
        || Quickshell.iconPath("application-x-executable")
  }

  // `quickshell ipc call tray icons|tipFor <id>`: tray icon positions (root
  // coordinates) and tooltip text, for checks and debugging. Only the focused
  // monitor's bar answers, so the target is registered once.
  IpcHandler {
    target: "tray"
    enabled: root.bar.screen?.name === Wm.focusedMonitorName
    function icons(): string {
      const out = []
      for (let i = 0; i < repeater.count; i++) {
        const it = repeater.itemAt(i)
        const p = it.mapToItem(null, 0, 0)
        out.push({ id: it.modelData.id, x: root.bar.screen.x + p.x, y: root.bar.screen.y + p.y, w: it.width, h: it.height })
      }
      return JSON.stringify(out)
    }
    function tipFor(id: string): string {
      for (let i = 0; i < repeater.count; i++)
        if (repeater.itemAt(i).modelData.id === id) return repeater.itemAt(i).tip
      return ""
    }
  }

  Repeater {
    id: repeater
    model: SystemTray.items

    IconImage {
      id: icon
      required property SystemTrayItem modelData
      readonly property var info: root.known[modelData.id] ?? null
      readonly property string menuStatus: info?.statusFromMenu ? (menu.children.values[0]?.text ?? "").replace(/\s+/g, " ").trim() : ""
      readonly property string tip: info
        ? [info.title + (menuStatus ? " — " + menuStatus : ""), info.hint].join("\n")
        : [modelData.tooltipTitle || modelData.title, modelData.tooltipDescription].filter(s => s).join("\n")

      anchors.verticalCenter: parent.verticalCenter
      implicitSize: 16
      source: root.iconFor(modelData.icon)

      function openMenu() {
        const p = icon.mapToItem(null, 0, icon.height)
        modelData.display(root.bar, p.x, p.y + 4)
      }

      // Reads the menu's entries (for menuStatus) without showing it.
      QsMenuOpener {
        id: menu
        menu: icon.info?.statusFromMenu ? icon.modelData.menu : null
      }

      MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
          const item = icon.modelData
          if (event.button === Qt.LeftButton && !item.onlyMenu && !icon.info) item.activate()
          else if (item.hasMenu) icon.openMenu()
        }
      }

      PopupWindow {
        visible: mouse.containsMouse && icon.tip !== ""
        anchor.item: icon
        anchor.rect.y: icon.height + 8
        implicitWidth: tipText.implicitWidth + 16
        implicitHeight: tipText.implicitHeight + 10
        color: Theme.bg

        Rectangle {
          anchors.fill: parent
          color: "transparent"
          border { width: 1; color: Theme.accent }
        }
        Text {
          id: tipText
          x: 8
          y: 5
          text: icon.tip
          color: Theme.fg
          font { family: Theme.font; pixelSize: Theme.fontSize - 1 }
        }
      }
    }
  }
}
