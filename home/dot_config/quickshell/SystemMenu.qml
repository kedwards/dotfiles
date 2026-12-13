// System menu, after Omarchy's: a centered list where a row either runs
// something or opens a submenu in place. Open/close with
// `quickshell ipc call menu toggle` (the bar's power icon, far right, does this).
// Arrows/hover move, Enter/click pick, Esc/Backspace/Left go back, then close.
// To add an entry, add a row to `menus`; `menu:` opens a submenu, `run:` a command.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "widgets"

PanelWindow {
  id: root
  visible: false

  readonly property int rowHeight: 34
  property bool canHibernate: false // set from logind's CanHibernate below

  // Info-only rows (no run/menu) are shown but can't be picked.
  readonly property var menus: ({
    root: [
      { icon: "󰀻", label: "Apps", run: ["quickshell", "ipc", "call", "launcher", "toggle"] },
      // Like Omarchy's About: fastfetch in a floating terminal (Hyprland rule on app-id "about"); any key closes it.
      { icon: "󰋽", label: "About", run: ["alacritty", "--class", "about", "-o", "window.dimensions.columns=100", "-o", "window.dimensions.lines=26", "-e", "bash", "-c", "fastfetch; read -rsn1"] },
      { icon: "󰐥", label: "System", menu: "system" },
    ],
    system: [
      { icon: "󰌾", label: "Lock", run: ["hyprlock"] },
      { icon: "󰍹", label: "Screensaver", run: ["quickshell", "ipc", "call", "screensaver", "start"] },
      { icon: "󰒲", label: "Suspend", run: ["systemctl", "suspend"] },
      ...(canHibernate ? [{ icon: "󰜗", label: "Hibernate", run: ["systemctl", "hibernate"] }] : []),
      // Ends the session; greetd then shows the login screen again (a console login returns to its prompt).
      { icon: "󰍃", label: "Logout", run: ["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""] },
      { icon: "󰜉", label: "Reboot", run: ["systemctl", "reboot"] },
      { icon: "󰐥", label: "Shutdown", run: ["systemctl", "poweroff"] },
    ],
  })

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

  property var path: ["root"] // menu stack; the last one is shown
  readonly property var rows: menus[path[path.length - 1]]

  function open() {
    path = ["root"]
    list.currentIndex = 0
    visible = true
    list.forceActiveFocus()
  }

  function pick(row) {
    if (!row) return
    if (row.menu) {
      path = [...path, row.menu]
      list.currentIndex = 0
    } else if (row.run) {
      visible = false // close first: Apps and Lock take the keyboard
      Quickshell.execDetached(row.run)
    }
  }

  function back() {
    if (path.length > 1) path = path.slice(0, -1)
    else visible = false
    list.currentIndex = 0
  }

  IpcHandler {
    target: "menu"
    function toggle(): void { root.visible ? root.visible = false : root.open() }
  }

  // Full-screen and transparent so a click outside the card closes it.
  anchors { top: true; bottom: true; left: true; right: true }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "menu"
  WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  MouseArea {
    anchors.fill: parent
    onClicked: root.visible = false
  }

  Rectangle {
    anchors.centerIn: parent
    width: 300
    height: list.height + 28
    color: Theme.bg
    border { width: 2; color: Theme.accent }

    MouseArea { anchors.fill: parent } // swallow clicks so they don't close the menu

    ListView {
      id: list
      x: 14
      y: 14
      width: parent.width - 28
      height: count * root.rowHeight
      interactive: false
      keyNavigationEnabled: true // defaults to `interactive`
      model: root.rows

      Keys.onEscapePressed: root.back()
      Keys.onLeftPressed: root.back()
      Keys.onReturnPressed: root.pick(root.rows[currentIndex])
      Keys.onEnterPressed: root.pick(root.rows[currentIndex])
      Keys.onRightPressed: root.pick(root.rows[currentIndex])
      Keys.onPressed: event => { if (event.key === Qt.Key_Backspace) root.back() }

      delegate: Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool active: !!(modelData.run || modelData.menu)
        readonly property bool current: ListView.isCurrentItem && active

        width: list.width
        height: root.rowHeight
        color: current ? Theme.selected : "transparent"

        BarText {
          id: glyph
          anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
          width: 22
          text: row.modelData.icon
          color: row.current ? Theme.accent : row.active ? Theme.fg : Theme.dim
        }
        BarText {
          anchors { left: glyph.right; leftMargin: 8; right: mark.left; verticalCenter: parent.verticalCenter }
          elide: Text.ElideRight
          text: row.modelData.label
          color: row.current ? Theme.accent : Theme.fg
        }
        BarText {
          id: mark
          anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
          text: row.modelData.menu ? "›" : ""
          color: Theme.dim
        }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          onEntered: list.currentIndex = row.index
          onClicked: root.pick(row.modelData)
        }
      }
    }
  }
}
