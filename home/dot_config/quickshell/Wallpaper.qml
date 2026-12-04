// The desktop wallpaper: a full-screen layer-shell window on the background
// layer, under all windows. It shows whatever ~/.local/state/wallpaper links
// to (set by the `wallpaper` script); with no link, Hyprland's background colour shows.
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
  id: root
  required property ShellScreen modelData
  required property int version // bumped by `quickshell ipc call wallpaper reload`
  screen: modelData

  WlrLayershell.layer: WlrLayer.Background
  WlrLayershell.namespace: "wallpaper"
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; bottom: true; left: true; right: true }
  color: "transparent"

  Image {
    anchors.fill: parent
    fillMode: Image.PreserveAspectCrop
    // Decode at screen size, not the photo's full resolution (a 24MP photo is ~100MB decoded).
    sourceSize: Qt.size(width, height)
    asynchronous: true
    cache: false
    // The query string is ignored for local files but makes the source change, forcing a re-read.
    source: "file://" + (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
            + "/wallpaper?v=" + root.version
  }
}
