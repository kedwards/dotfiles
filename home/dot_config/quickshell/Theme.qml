// A Singleton holds values every file shares
// Any file in this folder uses it as `Theme.fg`; files in widgets/ need `import ".."`.
pragma Singleton

import Quickshell
import QtQuick

Singleton {
  // Tokyo Night
  readonly property color bg: "#1a1b26"
  readonly property color bgAlt: "#24283b"
  readonly property color fg: "#c0caf5"
  readonly property color dim: "#565f89"
  readonly property color accent: "#7aa2f7"
  readonly property color warn: "#e0af68"
  readonly property color urgent: "#f7768e"
  readonly property color selected: Qt.rgba(fg.r, fg.g, fg.b, 0.08) // selected row, as in Omarchy's menu
  readonly property color line: Qt.rgba(fg.r, fg.g, fg.b, 0.12)     // panel separators

  readonly property string font: "JetBrains Mono"
  readonly property int fontSize: 13
  readonly property int barHeight: 28
}
