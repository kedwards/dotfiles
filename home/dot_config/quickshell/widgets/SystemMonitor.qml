// Lesson 8: your own data source, for things Quickshell has no service for.
// A Timer re-reads /proc files with FileView every 2s. The same pattern works
// for any file (temperatures, /sys/...). For command output instead of a file,
// use Process + StdioCollector.
//
// Like the i3 polybar module: one gauge icon instead of CPU and memory numbers.
// Coloured like the other icons normally, yellow at 75% and red at 90% of CPU load (1-minute load per
// core) or memory use, with the busier one's percentage shown only then.
// Click opens btop in a floating terminal (Hyprland rule on app-id "btop");
// clicking again closes it.
import Quickshell
import Quickshell.Io
import QtQuick
import ".."

PanelButton {
  id: root
  property int cpu: 0
  property int mem: 0
  readonly property bool cpuBusier: cpu >= mem
  readonly property int pct: cpuBusier ? cpu : mem

  // nf-md-gauge (U+F029A), the same Material Design set as the other bar icons.
  icon: "󰊚" + (pct >= 75 ? ` ${cpuBusier ? "CPU" : "MEM"} ${pct}%` : "")
  color: pct >= 90 ? Theme.urgent : pct >= 75 ? Theme.warn : hovered ? Theme.accent : Theme.fg

  // ^alacritty: pkill -f would otherwise also match the sh -c running it.
  onClicked: Quickshell.execDetached(["sh", "-c",
    "pkill -f '^alacritty --class btop' || exec alacritty --class btop --title 'System Monitor'"
    + " -o 'colors.primary.background=\"" + Theme.bg + "\"' -o 'colors.primary.foreground=\"" + Theme.fg + "\"'"
    + " -o window.padding.x=14 -o window.padding.y=10 -e btop"])

  // blockLoading: text() waits for reload() to finish instead of returning stale/empty text.
  FileView { id: loadavg; path: "/proc/loadavg"; blockLoading: true }
  FileView { id: cpuinfo; path: "/proc/cpuinfo"; blockLoading: true }
  FileView { id: meminfo; path: "/proc/meminfo"; blockLoading: true }

  readonly property int cores: Math.max(1, (cpuinfo.text().match(/^processor\s*:/gm) ?? []).length)

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      loadavg.reload()
      meminfo.reload()

      root.cpu = Math.floor(100 * Number(loadavg.text().split(" ")[0]) / root.cores)

      const kb = key => Number(meminfo.text().match(new RegExp(key + ":\\s+(\\d+)"))[1])
      root.mem = Math.floor(100 * (1 - kb("MemAvailable") / kb("MemTotal")))
    }
  }
}
