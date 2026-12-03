// Lesson 1: a Singleton holds values every file shares (like Omarchy's theme).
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

  readonly property string font: "JetBrains Mono"
  readonly property int fontSize: 13
  readonly property int barHeight: 28
}
