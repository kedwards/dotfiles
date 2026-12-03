// Lesson 3: the bar is a PanelWindow (a wlr-layer-shell surface) anchored to
// the top edge. Anchoring left+right stretches it; exclusive zone reserves
// space so tiled windows don't go under it.
//
// Like Omarchy's layout, it has left / center / right sections. To move a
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

  Row {
    id: left
    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
    spacing: 8 // same gap as between workspace numbers
    MenuButton {}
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
    SystemStats {}
    Audio {}
    Battery {}
    Tray { bar: bar }
  }
}
