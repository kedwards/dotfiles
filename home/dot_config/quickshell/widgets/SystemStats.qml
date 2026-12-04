// Lesson 8: your own data source, for things Quickshell has no service for.
// A Timer re-reads /proc files with FileView every 2s and works out CPU and
// memory use. The same pattern works for any file (temperatures, /sys/...).
// For command output instead of a file, use Process + StdioCollector.
import Quickshell.Io
import QtQuick
import ".."

BarText {
  id: root
  property int cpu: 0
  property int mem: 0
  property var lastCpu: null // [idle, total] from the previous read

  text: "󰍛 " + cpu + "%  󰘚 " + mem + "%"
  color: cpu > 85 || mem > 85 ? Theme.warn : Theme.fg

  // blockLoading: text() waits for reload() to finish instead of returning stale/empty text.
  FileView { id: stat; path: "/proc/stat"; blockLoading: true }
  FileView { id: meminfo; path: "/proc/meminfo"; blockLoading: true }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      stat.reload()
      meminfo.reload()

      // "cpu  user nice system idle iowait irq softirq ..."
      const f = stat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
      const idle = f[3] + f[4]
      const total = f.reduce((a, b) => a + b, 0)
      if (root.lastCpu) {
        const dt = total - root.lastCpu[1]
        root.cpu = dt > 0 ? Math.round(100 * (1 - (idle - root.lastCpu[0]) / dt)) : 0
      }
      root.lastCpu = [idle, total]

      const kb = key => Number(meminfo.text().match(new RegExp(key + ":\\s+(\\d+)"))[1])
      root.mem = Math.round(100 * (1 - kb("MemAvailable") / kb("MemTotal")))
    }
  }
}
