// App launcher laid out like the i3 rofi menu: an "Apps:" prompt over a
// 3-column grid of icon + name. Open/close with `quickshell ipc call launcher toggle`.
// Type to filter, arrows to move, Enter to launch, Esc or click outside to close.
// The card is built once and moved into the window for the running WM: a
// full-screen transparent layer-shell window under Hyprland (a click outside
// the card closes it), a centred FloatingWindow under i3 (losing focus closes it).
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

Scope {
  id: root
  property bool visible: false

  readonly property int columns: 3
  readonly property int rows: 10
  readonly property int rowHeight: 34

  // Desktop entry ids (file name minus .desktop) never shown: Debian's leftover Vim
  // (only vim-tiny is installed).
  readonly property var hidden: ["vim"]

  // Visible apps matching the search, by name.
  readonly property var apps: {
    const q = search.text.trim().toLowerCase()
    return DesktopEntries.applications.values
      .filter(a => !a.noDisplay && !hidden.includes(a.id) && (!q || [a.name, a.genericName, ...a.keywords].join(" ").toLowerCase().includes(q)))
      .sort((a, b) => a.name.localeCompare(b.name))
  }

  function open() {
    search.text = ""
    grid.currentIndex = 0
    visible = true
    search.forceActiveFocus()
  }

  function launch(app) {
    if (!app) return
    // execute() ignores Terminal=true, so terminal apps (btop, vim) need a terminal around them.
    if (app.runInTerminal) Quickshell.execDetached(["alacritty", "-e", ...app.command])
    else app.execute()
    visible = false
  }

  IpcHandler {
    target: "launcher"
    function toggle(): void { root.visible ? root.visible = false : root.open() }
  }

  Rectangle {
    id: card
    anchors.centerIn: parent
    width: 900
    height: column.implicitHeight + 40
    color: Theme.bg
    border { width: 2; color: Theme.fg }

    MouseArea { anchors.fill: parent } // swallow clicks so they don't close the launcher

    Column {
      id: column
      anchors { fill: parent; margins: 20 }
      spacing: 14

      Row {
        spacing: 8
        Text {
          text: "Apps:"
          color: Theme.accent
          font { family: Theme.font; pixelSize: Theme.fontSize + 1 }
        }
        TextInput {
          id: search
          width: column.width - 60
          color: Theme.fg
          selectionColor: Theme.accent
          font { family: Theme.font; pixelSize: Theme.fontSize + 1 }
          onTextChanged: grid.currentIndex = 0

          Keys.onEscapePressed: root.visible = false
          Keys.onReturnPressed: root.launch(root.apps[grid.currentIndex])
          Keys.onEnterPressed: root.launch(root.apps[grid.currentIndex])
          Keys.onUpPressed: grid.moveCurrentIndexUp()
          Keys.onDownPressed: grid.moveCurrentIndexDown()
          Keys.onLeftPressed: grid.moveCurrentIndexLeft()
          Keys.onRightPressed: grid.moveCurrentIndexRight()
          Keys.onTabPressed: grid.currentIndex = (grid.currentIndex + 1) % Math.max(1, grid.count)
        }
      }

      GridView {
        id: grid
        width: column.width
        // Up to `rows` rows, shrinking when fewer apps match (rofi's fixed-height: false).
        height: Math.max(1, Math.min(root.rows, Math.ceil(count / root.columns))) * root.rowHeight
        cellWidth: width / root.columns
        cellHeight: root.rowHeight
        clip: true
        model: root.apps
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
          id: cell
          required property var modelData
          required property int index
          readonly property bool current: GridView.isCurrentItem

          width: grid.cellWidth - 4
          height: grid.cellHeight - 4
          color: current ? Theme.selected : "transparent"

          Row {
            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
            spacing: 10
            IconImage {
              implicitSize: 22
              // Icon= may be a theme name or an absolute file path.
              source: cell.modelData.icon.startsWith("/") ? "file://" + cell.modelData.icon
                    : Quickshell.iconPath(cell.modelData.icon, true)
            }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              width: cell.width - 50
              elide: Text.ElideRight
              text: cell.modelData.name
              color: cell.current ? Theme.accent : Theme.fg
              font { family: Theme.font; pixelSize: Theme.fontSize }
            }
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: grid.currentIndex = cell.index
            onClicked: root.launch(cell.modelData)
          }
        }
      }
    }
  }

  FocusGrab {
    active: root.visible
    focused: card.Window.active
    onCleared: root.visible = false
  }

  LazyLoader {
    active: Wm.isHyprland
    // Full-screen and transparent so a click outside the card closes it.
    PanelWindow {
      visible: root.visible
      anchors { top: true; bottom: true; left: true; right: true }
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "launcher"
      WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      MouseArea {
        anchors.fill: parent
        onClicked: root.visible = false
      }
      Component.onCompleted: card.parent = contentItem
    }
  }

  LazyLoader {
    active: !Wm.isHyprland
    FloatingWindow {
      id: x11Window
      title: "qs-launcher"
      visible: root.visible
      implicitWidth: card.width
      implicitHeight: card.height
      color: Theme.bg
      Component.onCompleted: card.parent = contentItem
      onVisibleChanged: if (visible) place.run()
      // The card shrinks with the search results; keep it centred.
      onImplicitHeightChanged: if (visible) place.run()

      I3Float {
        id: place
        title: x11Window.title
        w: card.width
        h: card.height
        center: true
      }
    }
  }
}
