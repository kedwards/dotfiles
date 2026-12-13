// The bar is a PanelWindow (a wlr-layer-shell surface) anchored to
// the top edge. Anchoring left+right stretches it; exclusive zone reserves
// space so tiled windows don't go under it.
//
// The layout has left / center / right sections. To move a
// widget, move its line between sections.
import Quickshell
import QtQuick
import "widgets"

PanelWindow {
  id: bar
  required property ShellScreen modelData
  screen: modelData

  anchors { top: true; left: true; right: true }
  implicitHeight: Theme.barHeight
  color: Theme.bg

  property var openPopup: null // the PanelPopup currently open on this bar

  // Open/close a panel by name; `quickshell ipc call panel toggle <name>` (shell.qml)
  // calls this on the focused monitor's bar, so keybinds match the i3ctl menus.
  function togglePanel(name) {
    const panel = { monitors, bluetooth, wifi, audio, power: battery }[name]
    if (panel) panel.toggle()
  }

  Row {
    id: left
    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
    spacing: 8 // same gap as between workspace numbers
    // Left click: app launcher. Right click: searchable keybinding list (as i3's).
    PanelButton {
      icon: "󰀻"
      onClicked: mouse => Quickshell.execDetached(mouse.button === Qt.RightButton
        ? [Quickshell.env("HOME") + "/.local/bin/hypr-keybinds"]
        : ["quickshell", "ipc", "call", "launcher", "toggle"])
    }
    Workspaces {}
  }

  // Centered on the bar itself, not between left and right, so it never shifts.
  Row {
    anchors.centerIn: parent
    spacing: 12
    Clock { bar: bar }
  }

  Row {
    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
    spacing: 14
    SystemMonitor {}
    Monitors { id: monitors; bar: bar }
    BluetoothPanel { id: bluetooth; bar: bar }
    WifiPanel { id: wifi; bar: bar }
    Audio { id: audio; bar: bar }
    Battery { id: battery; bar: bar }
    Tray { bar: bar }
    // System menu: lock, screensaver, suspend, logout, reboot, shutdown, About.
    PanelButton {
      icon: "󰐥"
      onClicked: Quickshell.execDetached(["quickshell", "ipc", "call", "menu", "toggle"])
    }
  }
}
