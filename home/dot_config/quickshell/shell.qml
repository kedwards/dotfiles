// Entry point. One long-running process: everything (bar, popups, later
// notifications/OSD) lives under this ShellRoot
// Reload: Quickshell watches these files and hot-reloads on save.
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
  id: shell
  property int wallpaperVersion: 0

  // `quickshell ipc call wallpaper reload` (run by the wallpaper script).
  IpcHandler {
    target: "wallpaper"
    function reload(): void { shell.wallpaperVersion++ }
  }

  // Variants makes one Bar per monitor and adds/removes bars as
  // monitors come and go. Each Bar receives its screen as `modelData`.
  Variants {
    model: Quickshell.screens
    Bar {}
  }

  Variants {
    model: Quickshell.screens
    Wallpaper { version: shell.wallpaperVersion }
  }

  // One launcher; Hyprland opens it on the focused monitor.
  Launcher {}
  SystemMenu {}
  Screensaver {}
}
