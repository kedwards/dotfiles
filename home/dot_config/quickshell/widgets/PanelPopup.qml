// Lesson 14: a reusable container. `default property alias` sends whatever you
// write inside `PanelPopup { ... }` into the inner Column, so each panel only
// supplies its rows; the frame (Omarchy style: bg, 2px accent border, 14px
// padding, 380px wide) and the placement under its bar button live here once.
import Quickshell
import QtQuick
import ".."

PopupWindow {
  id: popup
  required property var bar     // the bar window it hangs from
  required property Item button // the bar button it lines up with
  default property alias content: list.data

  readonly property int pad: 14

  anchor.window: bar
  // Right edge of the popup lines up with the button's right edge.
  anchor.rect.x: button.mapToItem(null, button.width, 0).x - width
  anchor.rect.y: bar.height + 4
  implicitWidth: list.width + pad * 2
  implicitHeight: list.implicitHeight + pad * 2
  color: Theme.bg

  Rectangle {
    anchors.fill: parent
    color: "transparent"
    border { width: 2; color: Theme.accent }
  }

  Column {
    id: list
    x: popup.pad
    y: popup.pad
    width: 380
    spacing: 12
  }
}
