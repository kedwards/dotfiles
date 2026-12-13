// Login screen. greetd runs it as the _greetd user inside cage (a one-window
// kiosk compositor), so it is a plain window, not a layer-shell panel, and it
// can't read anything in your home. It looks like hyprlock and uses the bar's
// Theme.qml; run_onchange_after_greeter.sh installs both to /etc/greetd/quickshell.
// Try it without greetd: `quickshell -p home/.greeter` (logging in just shows an error).
import Quickshell
import Quickshell.Services.Greetd
import QtQuick

ShellRoot {
  FloatingWindow {
    id: root
    color: Theme.bg

    property bool busy: false      // Enter pressed; waiting on PAM
    property bool prompted: false  // PAM is waiting for the password
    property bool finger: false    // pam_fprintd is listening (common-auth on machines with a reader)
    property bool restartPending: false // start() was asked for mid-fingerprint; run it at the next prompt
    property string status: ""
    // shortcut: always starts on the first session; remembering the last one needs state the _greetd user can write.
    property var sessions: (Quickshell.env("GREETER_SESSIONS") || "Hyprland").split(",")
    property int session: 0

    function nextSession(step) { session = (session + step + sessions.length) % sessions.length }

    // The PAM conversation starts as soon as the greeter shows, not on Enter, so
    // pam_fprintd (first in common-auth) can log in on a touch with nothing typed.
    // Without a reader, PAM goes straight to the password prompt and waits there.
    //
    // Never cancel while PAM is between prompts: that is pam_fprintd verifying,
    // with the reader claimed. greetd 0.10's cancel then strands the session
    // worker in its conversation for good, holding the claim until reboot, and
    // every later pam_fprintd gets "AlreadyInUse" and silently falls through to
    // the password. So defer the restart to the next prompt, where cancelling is clean.
    function start() {
      if (!Greetd.available || user.text === "") return
      if (Greetd.state === GreetdState.Authenticating && !prompted) { restartPending = true; return }
      restartPending = false
      prompted = false
      finger = false
      if (Greetd.state !== GreetdState.Inactive) Greetd.cancelSession()
      Greetd.createSession(user.text)
    }

    // Enter: answer the password prompt, or, while pam_fprintd still holds the
    // conversation (up to its 10 s timeout), answer it as soon as it comes.
    function login() {
      if (busy || user.text === "") return
      busy = true
      status = ""
      if (prompted) {
        prompted = false
        Greetd.respond(password.text)
      } else if (Greetd.state === GreetdState.Inactive) start()
    }

    function fail(message) {
      status = message
      busy = false
      password.text = ""
      password.forceActiveFocus()
    }

    Component.onCompleted: start()

    Connections {
      target: Greetd
      // shortcut: answers every PAM prompt with the password; add a second field if OTP/2FA prompts appear.
      function onAuthMessage(message, error, responseRequired, echoResponse) {
        if (responseRequired) {
          root.prompted = true
          // A restart (another user typed in) waited for pam_fprintd to finish; the
          // password, if Enter was pressed, was meant for that user, so ask again.
          if (root.restartPending) { root.busy = false; Qt.callLater(root.start) }
          else if (root.busy) { root.prompted = false; Greetd.respond(password.text) }
          // pam_fprintd timed out (or missed) with nothing typed: start over so a touch still works.
          else if (root.finger && password.text === "") Qt.callLater(root.start)
          else root.finger = false
        }
        else if (error) root.status = message // "Failed to match fingerprint", then the password prompt
        else root.finger = true               // "Place your finger on the fingerprint reader"
      }
      // callLater: Greetd ends the failed session after this handler returns.
      function onAuthFailure(message) { root.fail("Wrong password"); Qt.callLater(root.start) }
      function onError(error) { root.fail(error) }
      // An interactive login shell, like logging in on a console: ~/.bashrc loads ~/.profile.d (PATH, mise, ssh agent).
      // greetd joins these with spaces into `sh -c "exec …"`, so no argument may contain a space.
      function onReadyToLaunch() { Greetd.launch(["bash", "-lic", root.sessions[root.session] === "i3" ? "start-i3" : "start-hyprland"]) }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Column {
      anchors.centerIn: parent
      spacing: 16

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Theme.fg
        font { family: Theme.font; pixelSize: 128 }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDate(clock.date, "dddd, MMMM d")
        color: Theme.accent
        font { family: Theme.font; pixelSize: 29 }
        bottomPadding: 48
      }

      // User, prefilled with the machine's owner; click it to log in as someone else.
      TextInput {
        id: user
        anchors.horizontalCenter: parent.horizontalCenter
        width: 400
        horizontalAlignment: TextInput.AlignHCenter
        text: Quickshell.env("GREETER_USER") || ""
        color: activeFocus ? Theme.accent : Theme.dim
        font { family: Theme.font; pixelSize: Theme.fontSize + 2 }
        selectByMouse: true
        KeyNavigation.tab: password
        onAccepted: password.forceActiveFocus()
        onEditingFinished: if (text !== Greetd.user) root.start() // someone else: start their conversation
      }

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 400
        height: 50
        radius: height / 2
        color: Theme.bg
        border { width: 3; color: root.status ? Theme.urgent : root.busy ? Theme.warn : Theme.accent }

        TextInput {
          id: password
          anchors { fill: parent; leftMargin: 24; rightMargin: 24 }
          verticalAlignment: TextInput.AlignVCenter
          horizontalAlignment: TextInput.AlignHCenter
          echoMode: TextInput.Password
          passwordCharacter: "•"
          cursorDelegate: Item {} // no caret, like hyprlock; it would sit on the placeholder
          enabled: !root.busy
          focus: true
          color: Theme.fg
          font { family: Theme.font; pixelSize: Theme.fontSize + 4 }
          KeyNavigation.tab: user
          onAccepted: root.login()
          onTextEdited: root.status = ""
          Keys.onUpPressed: root.nextSession(-1)
          Keys.onDownPressed: root.nextSession(1)

          Text {
            anchors.centerIn: parent
            visible: !password.text
            text: root.busy ? "Logging in…" : `Password for ${user.text}`
            color: Theme.dim
            font: password.font
          }
        }
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.status || (!Greetd.available ? "greetd not running · preview only"
            : root.finger ? "Type your password, or touch the fingerprint sensor"
            : "Type your password and press Enter")
        color: root.status ? Theme.urgent : Theme.dim
        font { family: Theme.font; pixelSize: Theme.fontSize }
      }

      // Session picker: click it, or press Up/Down in the password field.
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.sessions.length > 1
        text: `‹ ${root.sessions[root.session]} ›`
        color: Theme.accent
        font { family: Theme.font; pixelSize: Theme.fontSize + 2 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.nextSession(1) }
      }
    }
  }
}
