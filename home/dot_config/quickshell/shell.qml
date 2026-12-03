// Entry point. One long-running process: everything (bar, popups, later
// notifications/OSD) lives under this ShellRoot, which is the Omarchy model.
// Reload: Quickshell watches these files and hot-reloads on save.
import Quickshell
import QtQuick

ShellRoot {
  // Lesson 2: Variants makes one Bar per monitor and adds/removes bars as
  // monitors come and go. Each Bar receives its screen as `modelData`.
  Variants {
    model: Quickshell.screens
    Bar {}
  }
}
