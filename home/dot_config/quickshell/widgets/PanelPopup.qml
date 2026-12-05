// Lesson 14: a reusable container. `default property alias` sends whatever you
// write inside `PanelPopup { ... }` into the inner Column, so each panel only
// supplies its rows; the frame (Omarchy style: bg, 2px accent border, 14px
// padding, 380px wide) and the placement under its bar button live here once.
// It is a layer-shell PanelWindow, not a PopupWindow: popups attached to the bar
// never receive keyboard input, and the Wi-Fi panel needs it for passwords.
// One panel at a time: opening one closes the bar's other open panel, and a
// click anywhere outside the panel and the bar closes it, and so does Esc.
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import ".."

PanelWindow {
  id: popup
  required property var bar     // the bar window it hangs from
  required property Item button // the bar button it sits under
  default property alias content: list.data

  readonly property int pad: 14
  readonly property int gap: 4

  visible: false
  screen: bar.screen
  // Centred under its button, kept on screen; the bar's exclusive zone keeps it below the bar.
  anchors { top: true; left: true }
  // mapToItem isn't reactive; reading `visible` re-runs it on every open.
  margins {
    top: gap
    left: visible
        ? Math.max(gap, Math.min(bar.width - implicitWidth - gap,
            button.mapToItem(null, button.width / 2, 0).x - implicitWidth / 2))
        : 0
  }
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "panel"
  // Exclusive while open so Esc (and the Wi-Fi password field) work without a
  // click first; any click outside closes the panel and returns the keyboard.
  WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  onVisibleChanged: {
    if (!visible) return
    if (bar.openPopup && bar.openPopup !== popup) bar.openPopup.visible = false
    bar.openPopup = popup
    refocus()
  }

  // Give the keyboard back to the panel, e.g. after a focused field hides
  // (a hidden item drops focus, and then Esc would reach nothing).
  function refocus() { keys.forceActiveFocus() }

  // The bar is part of the grab, so clicking its buttons still works (and
  // clicking another panel's button switches panels via openPopup above).
  HyprlandFocusGrab {
    active: popup.visible
    windows: [popup, popup.bar]
    onCleared: popup.visible = false
  }

  implicitWidth: list.width + pad * 2
  implicitHeight: list.implicitHeight + pad * 2
  color: Theme.bg

  Rectangle {
    anchors.fill: parent
    color: "transparent"
    border { width: 2; color: Theme.accent }
  }

  // Keys bubble up from whatever has focus inside (e.g. the Wi-Fi password
  // field handles Esc itself first), so an unhandled Esc lands here.
  FocusScope {
    id: keys
    anchors.fill: parent
    focus: true
    Keys.onEscapePressed: popup.visible = false

    Column {
      id: list
      x: popup.pad
      y: popup.pad
      width: 380
      spacing: 12
    }
  }
}
