// Lesson 14: a reusable container. `default property alias` sends whatever you
// write inside `PanelPopup { ... }` into the inner Column, so each panel only
// supplies its rows; the frame (Omarchy style: bg, 2px accent border, 14px
// padding, 380px wide) and the placement under its bar button live here once.
// One panel at a time: opening one closes the bar's other open panel, and a
// click anywhere outside the panel and the bar closes it, and so does Esc.
//
// The body is built once and moved into the window for the running WM:
// - Hyprland: a layer-shell PanelWindow (a PopupWindow never gets keyboard
//   input, and the Wi-Fi panel needs it for passwords).
// - i3: a FloatingWindow; X11 panel windows are docks, which i3 never focuses.
import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

Scope {
  id: popup
  required property var bar     // the bar window it hangs from
  required property Item button // the bar button it sits under
  default property alias content: list.data
  property bool visible: false
  // While pinned (a polkit prompt is up), the panel lets go of the keyboard and
  // clicks elsewhere don't close it, so the password dialog can be used.
  property bool pinned: false

  readonly property int pad: 14
  property int contentWidth: 380 // the display panel is wider
  readonly property int gap: 4
  readonly property int implicitWidth: list.width + pad * 2
  readonly property int implicitHeight: list.implicitHeight + pad * 2
  // Left edge on the bar's screen: centred under its button, kept on screen.
  // mapToItem isn't reactive; reading `visible` re-runs it on every open.
  readonly property int left: visible
      ? Math.max(gap, Math.min(bar.width - implicitWidth - gap,
          button.mapToItem(null, button.width / 2, 0).x - implicitWidth / 2))
      : 0

  // Top-left of the panel in root (whole desktop) coordinates; it sits a gap
  // below the bar on the bar's screen under both window managers.
  readonly property point origin: Qt.point(bar.screen.x + left, bar.screen.y + bar.height + gap)

  onVisibleChanged: {
    if (!visible) return
    if (bar.openPopup && bar.openPopup !== popup) bar.openPopup.visible = false
    bar.openPopup = popup
  }

  // The panel itself; parented into whichever window below is loaded.
  Rectangle {
    id: body
    width: popup.implicitWidth
    height: popup.implicitHeight
    color: Theme.bg
    border { width: 2; color: Theme.accent }

    // Window-wide, so it fires whatever item inside has (or has lost) focus;
    // a Keys handler missed Esc after the Wi-Fi password field hid.
    Shortcut {
      sequence: "Escape"
      onActivated: popup.visible = false
    }

    Column {
      id: list
      x: popup.pad
      y: popup.pad
      width: popup.contentWidth
      spacing: 12
    }
  }

  FocusGrab {
    active: popup.visible && !popup.pinned
    // The bar is part of the grab, so clicking its buttons still works (and
    // clicking another panel's button switches panels via openPopup above).
    windows: [hyprWindow.item, popup.bar].filter(w => w)
    focused: body.Window.active
    onCleared: popup.visible = false
  }

  LazyLoader {
    id: hyprWindow
    active: Wm.isHyprland
    PanelWindow {
      visible: popup.visible
      screen: popup.bar.screen
      // The bar's exclusive zone keeps it below the bar.
      anchors { top: true; left: true }
      margins { top: popup.gap; left: popup.left }
      exclusionMode: ExclusionMode.Normal
      exclusiveZone: 0
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "panel"
      // Exclusive while open so Esc (and the Wi-Fi password field) work without a
      // click first; any click outside closes the panel and returns the keyboard.
      WlrLayershell.keyboardFocus: popup.visible && !popup.pinned ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      implicitWidth: popup.implicitWidth
      implicitHeight: popup.implicitHeight
      color: Theme.bg
      Component.onCompleted: body.parent = contentItem
    }
  }

  LazyLoader {
    active: !Wm.isHyprland
    FloatingWindow {
      id: x11Window
      // Unique, so I3Float moves this popup and not another bar's.
      title: "qs-popup-" + Math.random().toString(36).slice(2, 10)
      visible: popup.visible
      implicitWidth: popup.implicitWidth
      implicitHeight: popup.implicitHeight
      color: Theme.bg
      Component.onCompleted: body.parent = contentItem
      onVisibleChanged: if (visible) place.run()
      // Re-place when the panel grows or shrinks (e.g. Wi-Fi networks appear).
      onImplicitHeightChanged: if (visible) place.run()

      I3Float {
        id: place
        title: x11Window.title
        w: popup.implicitWidth
        h: popup.implicitHeight
        x0: popup.bar.screen.x + popup.left
        y0: popup.bar.screen.y + popup.bar.height + popup.gap
      }
    }
  }
}
