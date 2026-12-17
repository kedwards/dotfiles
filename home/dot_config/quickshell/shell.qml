//@ pragma UseQApplication
// (QApplication: tray menus are Qt platform menus and need it.)
//@ pragma IconTheme Adwaita
// (Adwaita, as GTK: without it Qt has no icon theme under i3 and tray icons
// such as update-notifier's *-symbolic ones show as missing.)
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

  // `quickshell ipc call wm state`: the window manager as the bar sees it.
  IpcHandler {
    target: "wm"
    function state(): string { return Wm.stateJson() }
    function goTo(key: string): void { Wm.goToWorkspace(key) }
  }

  // One handler per target here, not per bar: Quickshell registers a target
  // once, so a per-bar handler keeps answering from whichever bar registered.
  function focusedBar() {
    return bars.instances.find(b => b.screen?.name === Wm.focusedMonitorName) ?? bars.instances[0]
  }

  // `quickshell ipc call display state`: the display panel (the bar where it
  // is open, else the focused one).
  IpcHandler {
    target: "display"
    function state(): string {
      const bar = bars.instances.find(b => b.monitorsPanel.open) ?? shell.focusedBar()
      return bar.monitorsPanel.ipcState()
    }
  }

  // `quickshell ipc call tray icons|tipFor <id>`: the focused bar's tray.
  IpcHandler {
    target: "tray"
    function icons(): string { return shell.focusedBar().trayIcons.icons() }
    function tipFor(id: string): string { return shell.focusedBar().trayIcons.tipFor(id) }
  }

  // Variants makes one Bar per monitor and adds/removes bars as
  // monitors come and go. Each Bar receives its screen as `modelData`.
  Variants {
    id: bars
    model: Quickshell.screens
    Bar {}
  }

  // `quickshell ipc call panel toggle audio|wifi|bluetooth|power|fingerprint|system|monitors`
  // (Hyprland and i3 keybinds): opens that panel on the focused monitor's bar.
  IpcHandler {
    target: "panel"
    function toggle(name: string): void {
      const focused = Wm.focusedMonitorName
      const bar = bars.instances.find(b => b.screen?.name === focused) ?? bars.instances[0]
      bar?.togglePanel(name)
    }
  }

  // Hyprland only: under i3, feh draws the wallpaper (autorandr postswitch)
  // and i3ctl locks the screen.
  Variants {
    model: Wm.isHyprland ? Quickshell.screens : []
    Wallpaper { version: shell.wallpaperVersion }
  }

  // One launcher; Hyprland opens it on the focused monitor.
  Launcher {}
  LazyLoader {
    active: Wm.isHyprland
    Screensaver {}
  }
}
