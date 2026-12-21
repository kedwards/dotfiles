// The power icon at the far right of the bar and its panel: lock, screensaver,
// logout, reboot, shutdown, suspend, hibernate (as in i3's power menu, i3ctl
// power) plus About. Opens with a click or SUPER+SHIFT+E
// (`quickshell ipc call panel toggle system`), so it works from the keyboard:
// Up/Down or j/k move, Enter picks, Esc closes.
import Quickshell
import Quickshell.Io
import QtQuick
import ".."

PanelButton {
  id: root
  required property var bar
  function toggle() { popup.visible = !popup.visible } // keybinds, via Bar.togglePanel

  property bool canHibernate: false // set from logind's CanHibernate below
  property string uptime: ""

  readonly property var actions: [
    // i3 locks with i3ctl and has no Quickshell screensaver.
    { icon: "󰌾", label: "Lock", run: Wm.isHyprland ? ["hyprlock"] : ["i3ctl", "lock"] },
    ...(Wm.isHyprland ? [{ icon: "󰍹", label: "Screensaver", run: ["quickshell", "ipc", "call", "screensaver", "start"] }] : []),
    // Ends the session; greetd then shows the login screen again (a console login returns to its prompt).
    { icon: "󰍃", label: "Logout", run: ["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""] },
    { icon: "󰜉", label: "Reboot", run: ["systemctl", "reboot"] },
    { icon: "󰐥", label: "Shutdown", run: ["systemctl", "poweroff"] },
    { icon: "󰒲", label: "Suspend", run: ["systemctl", "suspend"] },
    ...(canHibernate ? [{ icon: "󰜗", label: "Hibernate", run: ["systemctl", "hibernate"] }] : []),
    // fastfetch in a floating terminal (Hyprland rule on app-id "popup.about", i3 rule on
    // class "popup.about"); any key closes it.
    { icon: "󰋽", label: "About", separated: true, run: ["ghostty", "--class=popup.about", "--config-file=" + Quickshell.env("HOME") + "/.config/ghostty/popup.ghostty", "--window-width=100", "--window-height=26", "-e", "bash", "-c", "fastfetch; read -rsn1"] },
  ]

  function pick(action) {
    if (!action) return
    popup.visible = false // close first: Lock and About take the keyboard
    Quickshell.execDetached(action.run)
  }

  function formatUptime(seconds) {
    const d = Math.floor(seconds / 86400), h = Math.floor(seconds % 86400 / 3600), m = Math.floor(seconds % 3600 / 60)
    return "Up " + (d > 0 ? `${d}d ${h}h` : h > 0 ? `${h}h ${m}m` : `${m}m`)
  }

  icon: "󰐥"
  onClicked: toggle()

  // CanHibernate is a logind method returning "yes"/"no"; hibernate also needs
  // swap and resume configured, which is what the method checks.
  Process {
    running: true
    command: ["busctl", "call", "org.freedesktop.login1", "/org/freedesktop/login1",
              "org.freedesktop.login1.Manager", "CanHibernate"]
    stdout: StdioCollector {
      onStreamFinished: root.canHibernate = text.includes("yes")
    }
  }

  FileView { id: uptimeFile; path: "/proc/uptime"; blockLoading: true }

  PanelPopup {
    id: popup
    bar: root.bar
    button: root

    onVisibleChanged: {
      if (!visible) return
      uptimeFile.reload()
      root.uptime = root.formatUptime(Number(uptimeFile.text().split(" ")[0]))
      list.currentIndex = 0
      list.forceActiveFocus()
    }

    PanelHero {
      icon: "󰐥"
      title: "System"
      subtitle: root.uptime
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    ListView {
      id: list
      width: parent.width
      height: contentHeight
      interactive: false
      keyNavigationEnabled: true
      model: root.actions

      Keys.onReturnPressed: root.pick(root.actions[currentIndex])
      Keys.onEnterPressed: root.pick(root.actions[currentIndex])
      Keys.onPressed: event => {
        if (event.key === Qt.Key_J) incrementCurrentIndex()
        else if (event.key === Qt.Key_K) decrementCurrentIndex()
      }

      delegate: Column {
        id: row
        required property var modelData
        required property int index
        readonly property bool current: ListView.isCurrentItem
        width: list.width

        // About sits apart from the power actions.
        Item {
          visible: row.modelData.separated === true
          width: parent.width
          height: 13
          Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: Theme.line }
        }

        Rectangle {
          width: parent.width
          height: 34
          color: row.current ? Theme.selected : "transparent"

          BarText {
            id: glyph
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            width: 22
            text: row.modelData.icon
            color: row.current ? Theme.accent : Theme.fg
          }
          BarText {
            anchors { left: glyph.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
            text: row.modelData.label
          }
          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: list.currentIndex = row.index
            onClicked: root.pick(row.modelData)
          }
        }
      }
    }
  }
}
