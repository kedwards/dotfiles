// Lesson 14: a reusable container. `default property alias` sends whatever you
// write inside `PanelPopup { ... }` into the inner Column, so each panel only
// supplies its rows; the frame (Omarchy style: bg, 2px accent border, 14px
// padding, 380px wide) and the placement under its bar button live here once.
// It is a layer-shell PanelWindow, not a PopupWindow: popups attached to the bar
// never receive keyboard input, and the Wi-Fi panel needs it for passwords.
import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

PanelWindow {
  id: popup
  required property var bar     // the bar window it hangs from
  required property Item button // the bar button it lines up with
  default property alias content: list.data

  readonly property int pad: 14

  visible: false
  screen: bar.screen
  // Anchored top-right; the bar's exclusive zone already keeps it below the bar.
  anchors { top: true; right: true }
  // mapToItem isn't reactive; reading `visible` re-runs it on every open.
  margins {
    top: 4
    right: visible ? bar.width - button.mapToItem(null, button.width, 0).x : 0
  }
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "panel"
  // OnDemand: the panel gets keys only once clicked, so opening it never steals typing.
  WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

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
