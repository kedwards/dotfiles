// The fingerprint icon on the bar and its panel: enroll, test and remove your
// fingers for login (greeter), unlock (hyprlock) and sudo. Shown only when
// fprintd finds a reader; run_once_install-fingerprint.sh sets up fprintd and PAM.
// Talks to fprintd through its CLI (fprintd-list/-enroll/-verify/-delete), the
// same tools you'd use in a terminal. Enroll and remove are polkit-protected
// (auth_self_keep), so the first one asks for your password in lxpolkit.
// Opens with a click or `quickshell ipc call panel toggle fingerprint`.
import Quickshell
import Quickshell.Io
import QtQuick
import ".."

PanelButton {
  id: root
  required property var bar
  function toggle() { popup.visible = !popup.visible } // keybinds, via Bar.togglePanel

  readonly property string user: Quickshell.env("USER")
  readonly property var hands: [
    { name: "Left", fingers: ["left-thumb", "left-index-finger", "left-middle-finger", "left-ring-finger", "left-little-finger"] },
    { name: "Right", fingers: ["right-thumb", "right-index-finger", "right-middle-finger", "right-ring-finger", "right-little-finger"] },
  ]

  property string device: ""   // reader name; "" hides the icon
  property string devicePath: ""
  property var enrolled: []    // fprintd finger names
  property int stages: 0       // scans needed per enrollment
  property int stage: 0
  property string busy: ""     // "", "enroll", "verify", "delete"
  property string finger: ""   // finger being enrolled or removed
  property string message: ""
  property bool failed: false

  // "right-index-finger" -> "Right index"
  function label(f) {
    const s = f.replace(/-finger$/, "").replace("-", " ")
    return s.charAt(0).toUpperCase() + s.slice(1)
  }
  function shortLabel(f) {
    const s = label(f).split(" ")[1]
    return s.charAt(0).toUpperCase() + s.slice(1)
  }
  function say(text, error) { message = text; failed = error === true }
  // Why an fprintd tool failed, from its output (it prints errors on stdout).
  function reason(out, fallback) {
    if (out.includes("AlreadyInUse")) return "Reader is in use"
    if (/PermissionDenied|Not Authorized/.test(out)) return "Not authorized"
    return fallback
  }

  function refresh() { list.running = true }
  function enroll(f) {
    if (busy) return
    finger = f
    stage = 0
    busy = "enroll"
    say("Touch the sensor", false)
    stagesProc.running = true
    enrollProc.running = true
  }
  function verify() {
    if (busy || enrolled.length === 0) return
    busy = "verify"
    say("Touch the sensor", false)
    verifyProc.running = true
  }
  function remove(f) {
    if (busy) return
    finger = f
    busy = "delete"
    say("", false)
    deleteProc.running = true
  }
  function cancel() {
    enrollProc.running = false
    verifyProc.running = false
    busy = ""
    say("", false)
  }

  icon: "󰈷"
  visible: device !== ""
  color: hovered || busy ? Theme.accent : Theme.fg
  onClicked: toggle()

  Component.onCompleted: refresh()

  // fprintd-list prints "Device at <path>", "Fingerprints for user U on NAME (press):"
  // or "User U has no fingers enrolled for NAME.", then " - #0: right-index-finger".
  Process {
    id: list
    command: ["fprintd-list", root.user]
    stdout: StdioCollector {
      onStreamFinished: {
        const path = text.match(/^Device at (\S+)/m)
        const name = text.match(/ on (.+) \(\w+\):$/m) ?? text.match(/no fingers enrolled for (.+)\.$/m)
        root.devicePath = path ? path[1] : ""
        root.device = path ? (name ? name[1] : "Fingerprint reader") : ""
        root.enrolled = text.split("\n").map(l => l.match(/^ - #\d+: (\S+)$/)).filter(m => m).map(m => m[1])
      }
    }
  }

  Process {
    id: stagesProc
    command: ["busctl", "get-property", "net.reactivated.Fprint", root.devicePath,
              "net.reactivated.Fprint.Device", "num-enroll-stages"]
    stdout: StdioCollector { onStreamFinished: root.stages = Number(text.split(" ")[1]) || 0 }
  }

  // stdbuf: fprintd prints through stdio, which buffers a pipe until exit.
  Process {
    id: enrollProc
    command: ["stdbuf", "-oL", "fprintd-enroll", "-f", root.finger, root.user]
    property bool done: false
    property string out: ""
    onStarted: { done = false; out = "" }
    stdout: SplitParser {
      onRead: line => {
        const r = line.match(/^Enroll result: (\S+)/)
        if (!r) { enrollProc.out += line + "\n"; return }
        switch (r[1]) {
        case "enroll-stage-passed": root.stage++; root.say("Lift and touch again", false); break
        case "enroll-completed": enrollProc.done = true; root.say(root.label(root.finger) + " enrolled", false); break
        case "enroll-retry-scan": root.say("Couldn't read that; touch again", false); break
        case "enroll-swipe-too-short":
        case "enroll-finger-not-centered": root.say("Centre your finger and touch again", false); break
        case "enroll-remove-and-retry": root.say("Lift your finger, then touch again", false); break
        case "enroll-duplicate": enrollProc.done = true; root.say("That finger is already enrolled", true); break
        case "enroll-data-full": enrollProc.done = true; root.say("The reader's storage is full", true); break
        default: enrollProc.done = true; root.say("Enrollment failed (" + r[1] + ")", true)
        }
      }
    }
    onExited: code => {
      if (root.busy !== "enroll") return // cancelled
      if (code !== 0 && !done)
        root.say(root.reason(out, "Enrollment failed"), true)
      root.busy = ""
      root.refresh()
    }
  }

  Process {
    id: verifyProc
    command: ["stdbuf", "-oL", "fprintd-verify", root.user]
    property bool done: false
    property string out: ""
    onStarted: { done = false; out = "" }
    stdout: SplitParser {
      onRead: line => {
        const r = line.match(/^Verify result: (\S+)/)
        if (!r) { verifyProc.out += line + "\n"; return }
        verifyProc.done = line.endsWith("(done)")
        if (r[1] === "verify-match") root.say("Match", false)
        else if (r[1] === "verify-no-match") root.say("No match", true)
        else root.say("Couldn't read that; touch again", false)
      }
    }
    onExited: code => {
      if (root.busy !== "verify") return // cancelled
      if (code !== 0 && !done) root.say(root.reason(out, "Test failed"), true)
      root.busy = ""
    }
  }

  Process {
    id: deleteProc
    command: ["fprintd-delete", root.user, "-f", root.finger]
    property string out: ""
    onStarted: out = ""
    stdout: SplitParser { onRead: line => deleteProc.out += line + "\n" }
    onExited: code => {
      root.busy = ""
      root.say(code === 0 ? root.label(root.finger) + " removed"
             : root.reason(out, "Couldn't remove it"), code !== 0)
      root.refresh()
    }
  }

  PanelPopup {
    id: popup
    bar: root.bar
    button: root
    // Let lxpolkit's password dialog take the keyboard and clicks while fprintd asks.
    pinned: root.busy === "enroll" || root.busy === "delete"

    onVisibleChanged: {
      if (!visible) {
        if (root.busy === "verify") root.cancel()
        return
      }
      if (!root.busy) root.say("", false)
      root.refresh()
    }

    PanelHero {
      icon: "󰈷"
      iconColor: root.busy ? Theme.accent : Theme.fg
      title: "Fingerprints"
      subtitle: root.device + " · " + (root.enrolled.length === 1 ? "1 finger" : root.enrolled.length + " fingers")

      PanelPill {
        visible: root.enrolled.length > 0 && root.busy !== "enroll"
        text: root.busy === "verify" ? "Stop" : "Test"
        active: root.busy === "verify"
        onClicked: root.busy === "verify" ? root.cancel() : root.verify()
      }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    // Enrolling: which finger, a bar of scans done, what to do next.
    Column {
      visible: root.busy === "enroll"
      width: parent.width
      spacing: 10

      BarText { text: root.label(root.finger); font.bold: true }
      Rectangle {
        width: parent.width
        height: 6
        color: Theme.line
        Rectangle {
          height: parent.height
          width: root.stages > 0 ? parent.width * Math.min(root.stage / root.stages, 1) : 0
          color: Theme.accent
          Behavior on width { NumberAnimation { duration: 150 } }
        }
      }
      Item {
        width: parent.width
        height: cancelPill.implicitHeight
        BarText {
          anchors { left: parent.left; verticalCenter: parent.verticalCenter }
          text: root.stages > 0 ? `${root.stage} / ${root.stages}` : ""
          color: Theme.dim
          font.pixelSize: Theme.fontSize - 2
        }
        PanelPill {
          id: cancelPill
          anchors.right: parent.right
          text: "Cancel"
          onClicked: root.cancel()
        }
      }
    }

    // Enrolled fingers; the bin removes one (click twice: the first click asks).
    Column {
      visible: root.busy !== "enroll" && root.enrolled.length > 0
      width: parent.width
      spacing: 4

      BarText { text: "Enrolled"; color: Theme.dim; font { pixelSize: Theme.fontSize - 2; bold: true } }
      Repeater {
        model: root.enrolled
        Rectangle {
          id: row
          required property string modelData
          property bool confirm: false
          width: parent.width
          height: 32
          color: area.containsMouse ? Theme.selected : "transparent"

          BarText {
            id: glyph
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            text: "󰈷"
            color: Theme.accent
          }
          BarText {
            anchors { left: glyph.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
            text: row.confirm ? "Remove " + root.label(row.modelData).toLowerCase() + "?" : root.label(row.modelData)
            color: row.confirm ? Theme.urgent : Theme.fg
          }
          MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onExited: row.confirm = false
          }
          PanelButton {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            icon: "󰆴"
            color: row.confirm ? Theme.urgent : hovered ? Theme.accent : Theme.dim
            onClicked: {
              if (row.confirm) root.remove(row.modelData)
              row.confirm = !row.confirm
            }
          }
        }
      }
    }

    // Add a finger: one row of pills per hand; enrolled fingers are outlined.
    Column {
      visible: root.busy !== "enroll"
      width: parent.width
      spacing: 6

      BarText { text: "Add a finger"; color: Theme.dim; font { pixelSize: Theme.fontSize - 2; bold: true } }
      Repeater {
        model: root.hands
        Row {
          id: hand
          required property var modelData
          spacing: 6
          BarText {
            width: 48
            anchors.verticalCenter: parent.verticalCenter
            text: hand.modelData.name
            color: Theme.dim
            font.pixelSize: Theme.fontSize - 2
          }
          Repeater {
            model: hand.modelData.fingers
            PanelPill {
              required property string modelData
              width: 60
              text: root.shortLabel(modelData)
              active: root.enrolled.includes(modelData)
              opacity: root.busy ? 0.5 : 1
              onClicked: if (!active) root.enroll(modelData)
            }
          }
        }
      }
    }

    BarText {
      visible: text !== ""
      width: parent.width
      wrapMode: Text.WordWrap
      text: root.message || (root.enrolled.length === 0 && !root.busy
          ? "Enroll a finger to log in, unlock and sudo with it. Your password still works." : "")
      color: root.failed ? Theme.urgent : root.message ? Theme.accent : Theme.dim
      font.pixelSize: Theme.fontSize - 1
    }
  }
}
