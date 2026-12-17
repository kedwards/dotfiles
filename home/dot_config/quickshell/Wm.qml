// The window manager, whichever is running: Hyprland or i3. Widgets use `Wm.*`
// and never import Quickshell.Hyprland / Quickshell.I3 themselves, so the same
// bar runs in both sessions. Each binding only touches the running WM's
// singleton (QML evaluates the taken branch only), so the other one never
// tries to connect.
pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.I3
import QtQuick

Singleton {
  id: wm

  readonly property string name: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "hyprland" : "i3"
  readonly property bool isHyprland: name === "hyprland"

  // [{ key, label, number, urgent, focused, visible, monitorName }], by number
  // then name. visible: shown on its monitor (focused or not).
  // key is what goToWorkspace takes: the Hyprland id, or the i3 workspace name.
  readonly property var workspaces: {
    const list = isHyprland
      ? Hyprland.workspaces.values.filter(w => w.id > 0).map(w => ({
          key: String(w.id), label: String(w.id), number: w.id, urgent: w.urgent,
          focused: Hyprland.focusedWorkspace?.id === w.id,
          visible: w.monitor?.activeWorkspace?.id === w.id, monitorName: w.monitor?.name ?? ""
        }))
      : I3.workspaces.values.map(w => ({
          key: w.name, label: w.number >= 0 ? String(w.number) : w.name, number: w.number,
          urgent: w.urgent, focused: w.focused, visible: w.active, monitorName: w.monitor?.name ?? ""
        }))
    // Named i3 workspaces (number -1) after the numbered ones.
    const rank = w => w.number >= 0 ? w.number : Number.MAX_SAFE_INTEGER
    return list.sort((a, b) => rank(a) - rank(b) || a.key.localeCompare(b.key))
  }

  readonly property string focusedMonitorName: (isHyprland ? Hyprland.focusedMonitor?.name : I3.focusedMonitor?.name) ?? ""

  // Active i3 binding mode or Hyprland submap; "" in the default one.
  property string mode: ""

  function goToWorkspace(key: string): void {
    if (isHyprland) Hyprland.dispatch(`hl.dsp.focus({ workspace = "${key}" })`)
    else I3.dispatch(`workspace "${key}"`)
  }

  Connections {
    target: wm.isHyprland ? Hyprland : null
    function onRawEvent(event) {
      if (event.name === "submap") wm.mode = event.data
    }
  }

  LazyLoader {
    active: !wm.isHyprland
    I3IpcListener {
      subscriptions: ["mode"]
      onIpcEvent: event => {
        const change = JSON.parse(event.data).change ?? "default"
        wm.mode = change === "default" ? "" : change
      }
    }
  }

  // What the bar sees, as JSON (`quickshell ipc call wm state`, in shell.qml).
  function stateJson(): string {
    return JSON.stringify({ name, focusedMonitorName, mode, workspaces })
  }
}
