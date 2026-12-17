// Close a popup when the user goes elsewhere, under either window manager.
// Hyprland: HyprlandFocusGrab; a click outside `windows` emits cleared().
// i3: popups are normal (focused) windows, so losing focus (a click on another
// window, a workspace switch) emits cleared(). The caller binds `focused` to
// `Window.active` of an item inside its popup window.
import Quickshell
import Quickshell.Hyprland
import QtQuick

Scope {
  id: grab
  property bool active: false
  property var windows: []      // Hyprland: windows that don't count as outside
  property bool focused: false  // i3: the popup window has the keyboard
  signal cleared()

  LazyLoader {
    active: Wm.isHyprland
    HyprlandFocusGrab {
      active: grab.active
      windows: grab.windows
      onCleared: grab.cleared()
    }
  }

  // i3: only a loss of focus the popup had counts; it starts unfocused while it maps.
  property bool hadFocus: false
  onActiveChanged: hadFocus = active && focused
  onFocusedChanged: {
    if (Wm.isHyprland || !active) return
    if (focused) hadFocus = true
    else if (hadFocus) {
      hadFocus = false
      cleared()
    }
  }
}
