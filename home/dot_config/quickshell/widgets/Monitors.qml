// The display panel: the connected monitors drawn where they sit; drag one
// against the side of another to move it there. Per monitor: on/off,
// resolution, refresh rate, rotation, scale (Hyprland) or primary (i3);
// Extend/Mirror; saved layouts. Every change applies at once and reverts after
// 15s unless kept (displayctl owns that timer, so it reverts even if the panel
// dies); Keep saves it into the current layout, or asks for a name.
// All the window-manager work is in `displayctl`; geometry in DisplayLayout.js.
import Quickshell
import Quickshell.Io
import QtQuick
import "DisplayLayout.js" as DL
import ".."

PanelButton {
  id: root
  required property var bar
  function toggle() { popup.visible = !popup.visible } // keybinds, via Bar.togglePanel

  icon: "󰍹"
  onClicked: toggle()

  property var st: null          // `displayctl list`
  property var layouts: []       // `displayctl layouts`
  property var dotfiles: null    // `displayctl dotfiles-status <layout>`
  property int selected: 0       // index into st.monitors
  property int countdown: 0      // seconds left before displayctl reverts (from `list`)
  property bool askName: false   // Keep with no saved layout for these monitors
  property string message: ""    // last error (apply failed, name taken)
  // A change is on its way: ignore new ones until it lands (a second apply
  // started meanwhile would be dropped).
  readonly property bool busy: applyProc.running || revertProc.running || loadProc.running
  readonly property var sel: st?.monitors?.[selected] ?? null
  readonly property int enabledCount: st ? st.monitors.filter(m => m.enabled).length : 0

  // A labelled row of pills: [{text, active, act()}].
  component Choices: Column {
    id: ch
    property string label
    property var items: []
    enabled: !root.busy
    spacing: 6
    width: parent?.width ?? 0
    BarText { text: ch.label; color: Theme.dim; font { pixelSize: Theme.fontSize - 2; bold: true } }
    Flow {
      width: ch.width
      spacing: 6
      Repeater {
        model: ch.items
        PanelPill {
          required property var modelData
          text: modelData.text
          active: modelData.active
          onClicked: modelData.act()
        }
      }
    }
  }

  // --- displayctl ------------------------------------------------------------
  function refresh() {
    listProc.running = true
    layoutsProc.running = true
  }

  function apply(state) {
    if (busy) return
    message = ""
    applyProc.command = ["sh", "-c", "printf '%s' \"$1\" | displayctl apply", "sh", JSON.stringify(state)]
    applyProc.running = true
  }

  function edit(fn) { // change the selected monitor in a copy of the state, then apply
    const state = JSON.parse(JSON.stringify(st))
    fn(state.monitors[selected], state)
    apply(state)
  }

  function keep() {
    countdown = 0
    message = ""
    keepProc.running = true
  }

  function revert() {
    countdown = 0
    askName = false
    revertProc.running = true
  }

  function saveAs(name) {
    askName = false
    saveProc.command = name ? ["displayctl", "save", name] : ["displayctl", "save"]
    saveProc.running = true
  }

  Process {
    id: listProc
    command: ["displayctl", "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.st = JSON.parse(text) } catch (e) { return }
        if (root.selected >= root.st.monitors.length) root.selected = 0
        // The countdown is displayctl's: shown in every bar's panel, and still
        // right if the bar that made the change went away with its monitor.
        root.countdown = root.st.pending?.seconds ?? 0
        if (root.st.layout) {
          dotProc.command = ["displayctl", "dotfiles-status", root.st.layout]
          dotProc.running = true
        } else root.dotfiles = null
      }
    }
  }
  Process {
    id: layoutsProc
    command: ["displayctl", "layouts"]
    stdout: StdioCollector { onStreamFinished: { try { root.layouts = JSON.parse(text) } catch (e) {} } }
  }
  Process {
    id: dotProc
    stdout: StdioCollector { onStreamFinished: { try { root.dotfiles = JSON.parse(text) } catch (e) {} } }
  }
  Process {
    id: dotAddProc
    onExited: root.refresh()
  }
  Process {
    id: applyProc
    stderr: StdioCollector { id: applyErr }
    onExited: code => {
      if (code !== 0) root.message = code === 2 ? "Not applied: no monitor would be on"
                                               : "Change failed; reverting shortly"
      root.refresh()
    }
  }
  Process {
    id: keepProc
    command: ["displayctl", "keep"]
    onExited: {
      if (root.st?.layout) root.saveAs("")
      else root.askName = true
    }
  }
  Process {
    id: revertProc
    command: ["displayctl", "revert"]
    onExited: root.refresh()
  }
  Process {
    id: saveProc
    onExited: code => {
      // 2: no saved layout matches these monitors (needs a name);
      // 3: that name belongs to another set of monitors.
      if (code === 2) root.askName = true
      else if (code === 3) { root.askName = true; root.message = "That name is used by another layout" }
      root.refresh()
    }
  }
  Process {
    id: loadProc
    onExited: root.refresh()
  }

  // Mirrors displayctl's own 15s timer; when it runs out displayctl has reverted.
  Timer {
    running: root.countdown > 0
    interval: 1000
    repeat: true
    onTriggered: {
      root.countdown--
      if (root.countdown === 0) refreshLater.restart()
    }
  }
  Timer { id: refreshLater; interval: 1500; onTriggered: root.refresh() }

  readonly property bool open: popup.visible

  // What the panel shows, with on-screen rectangles (root coordinates), for
  // `quickshell ipc call display state` (shell.qml) and checks.
  function ipcState(): string {
      const o = popup.origin
      const box = item => {
        if (!item || !item.visible) return null
        const p = item.mapToItem(null, 0, 0) // window coordinates
        return { x: o.x + p.x, y: o.y + p.y, w: item.width, h: item.height }
      }
      const rects = []
      for (let i = 0; i < rectRepeater.count; i++) {
        const r = rectRepeater.itemAt(i)
        if (r) rects.push(Object.assign({ id: r.mon.id }, box(r)))
      }
      return JSON.stringify({
        open: popup.visible, selected: root.selected, countdown: root.countdown, askName: root.askName,
        layout: root.st?.layout ?? null, canvas: box(canvas), rects,
        keepButton: box(keepBtn), revertButton: box(revertBtn)
      })
  }

  PanelPopup {
    id: popup
    bar: root.bar
    button: root
    contentWidth: 560
    // Closing with an unconfirmed change reverts it (as Revert would).
    onVisibleChanged: {
      if (visible) root.refresh()
      else if (root.countdown > 0) root.revert()
    }

    PanelHero {
      icon: "󰍹"
      title: "Displays"
      subtitle: root.st ? (root.st.layout ? "Layout: " + root.st.layout : "Unsaved layout") : ""
      Row {
        spacing: 6
        PanelPill { text: "Extend"; active: root.st && !root.st.mirror; onClicked: if (root.st?.mirror) root.apply(DL.extended(root.st)) }
        PanelPill { text: "Mirror"; active: root.st?.mirror ?? false; onClicked: if (root.st && !root.st.mirror && root.enabledCount > 1) root.apply(DL.mirrored(root.st)) }
      }
    }

    // --- the layout canvas ------------------------------------------------------
    Rectangle {
      id: canvas
      enabled: !root.busy
      width: parent.width
      height: 190
      color: Theme.selected
      readonly property var f: root.st ? DL.fit(root.st.monitors, width, height, 16) : ({ scale: 1, ox: 0, oy: 0 })

      Repeater {
        id: rectRepeater
        model: root.st ? root.st.monitors.filter(m => m.enabled) : []

        Rectangle {
          id: mr
          required property var modelData
          readonly property var mon: modelData
          readonly property int index: root.st.monitors.findIndex(m => m.id === mon.id)
          readonly property var size: DL.logicalSize(mon)
          x: mon.x * canvas.f.scale + canvas.f.ox
          y: mon.y * canvas.f.scale + canvas.f.oy
          width: size.w * canvas.f.scale - 2
          height: size.h * canvas.f.scale - 2
          color: index === root.selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Theme.bgAlt
          border { width: 2; color: index === root.selected ? Theme.accent : Theme.dim }
          z: drag.drag.active ? 1 : 0

          Column {
            anchors.centerIn: parent
            BarText { anchors.horizontalCenter: parent.horizontalCenter; text: mr.mon.label; font.pixelSize: Theme.fontSize - 2 }
            BarText {
              anchors.horizontalCenter: parent.horizontalCenter
              text: mr.mon.output + (mr.mon.primary ? " · primary" : "")
              color: Theme.dim
              font.pixelSize: Theme.fontSize - 3
            }
          }

          MouseArea {
            id: drag
            anchors.fill: parent
            drag.target: root.st && !root.st.mirror && root.enabledCount > 1 ? mr : null
            onPressed: root.selected = mr.index
            onReleased: {
              if (!drag.drag.active && Math.abs(mr.x - (mr.mon.x * canvas.f.scale + canvas.f.ox)) < 2) return
              const lx = (mr.x - canvas.f.ox) / canvas.f.scale
              const ly = (mr.y - canvas.f.oy) / canvas.f.scale
              const snapped = DL.snap(root.st.monitors, mr.index, Math.round(lx), Math.round(ly))
              root.apply(Object.assign({}, root.st, { monitors: snapped }))
            }
          }
        }
      }
    }

    // --- the selected monitor ---------------------------------------------------
    Item {
      width: parent.width
      height: selTitle.height
      visible: root.sel !== null
      BarText {
        id: selTitle
        text: root.sel ? `${root.sel.label} (${root.sel.output})` : ""
        font.bold: true
      }
      PanelSwitch {
        anchors.right: parent.right
        // The last monitor that is on can't be turned off.
        visible: root.sel !== null && !(root.sel.enabled && root.enabledCount === 1)
        enabled: !root.busy
        checked: root.sel?.enabled ?? false
        onToggled: {
          if (root.sel.enabled) root.edit(m => m.enabled = false)
          else root.apply(Object.assign({}, root.st, { monitors: DL.placeRight(root.st.monitors, root.selected) }))
        }
      }
    }

    Choices {
      visible: root.sel?.enabled ?? false
      label: "Resolution"
      items: {
        const m = root.sel
        if (!m) return []
        // Largest sizes first, at most 8, always including the current one.
        const seen = new Set(), out = []
        const sizes = m.modes.filter(md => {
          const k = `${md.width}x${md.height}`
          if (seen.has(k)) return false
          seen.add(k)
          return true
        }).sort((a, b) => b.width * b.height - a.width * a.height)
        const shown = sizes.slice(0, 8)
        if (!shown.some(md => md.width === m.mode.width && md.height === m.mode.height))
          shown.splice(7, 1, sizes.find(md => md.width === m.mode.width && md.height === m.mode.height) ?? m.mode)
        for (const md of shown) {
          const k = `${md.width}×${md.height}`
          out.push({ text: k, active: md.width === m.mode.width && md.height === m.mode.height,
            act: () => root.edit(mm => {
              const best = mm.modes.filter(x => x.width === md.width && x.height === md.height).sort((a, b) => b.refresh - a.refresh)[0]
              mm.mode = { width: best.width, height: best.height, refresh: best.refresh }
            }) })
        }
        return out
      }
    }

    Choices {
      visible: root.sel?.enabled ?? false
      label: "Refresh rate"
      items: {
        const m = root.sel
        if (!m) return []
        return m.modes.filter(md => md.width === m.mode.width && md.height === m.mode.height)
          .sort((a, b) => b.refresh - a.refresh)
          .map(md => ({ text: `${Math.round(md.refresh * 100) / 100} Hz`, active: md.refresh === m.mode.refresh,
            act: () => root.edit(mm => mm.mode = { width: md.width, height: md.height, refresh: md.refresh }) }))
      }
    }

    Choices {
      visible: (root.sel?.enabled ?? false) && !(root.st?.mirror ?? false)
      label: "Rotation"
      items: root.sel ? [0, 90, 180, 270].map(r => ({ text: `${r}°`, active: root.sel.rotation === r,
        act: () => root.edit(mm => mm.rotation = r) })) : []
    }

    Choices {
      visible: Wm.isHyprland && (root.sel?.enabled ?? false)
      label: "Scale"
      items: root.sel ? [1, 1.25, 1.5, 1.6, 2].map(s => ({ text: `${s}x`, active: root.sel.scale === s,
        act: () => root.edit(mm => mm.scale = s) })) : []
    }

    Item {
      width: parent.width
      height: 24
      visible: !Wm.isHyprland && (root.sel?.enabled ?? false)
      BarText { anchors.verticalCenter: parent.verticalCenter; text: "Primary (tray and main bar)"; color: Theme.dim }
      PanelSwitch {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        checked: root.sel?.primary ?? false
        onToggled: if (!root.sel.primary) root.edit((mm, state) => state.monitors.forEach(x => x.primary = x === mm))
      }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.line }

    // --- saved layouts ----------------------------------------------------------
    Choices {
      label: "Saved layouts for these monitors"
      visible: items.length > 0
      items: root.layouts.filter(l => l.matches).map(l => ({ text: l.name + (l.auto ? "" : " (manual)"),
        active: l.name === root.st?.layout,
        act: () => { loadProc.command = ["displayctl", "load", l.name]; loadProc.running = true } }))
    }

    Item {
      width: parent.width
      height: 24
      visible: !!root.st?.layout && !!root.dotfiles && (!root.dotfiles.managed || root.dotfiles.differs)
      BarText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.dotfiles?.managed ? `"${root.st?.layout}" differs from dotfiles` : `"${root.st?.layout}" not in dotfiles`
        color: Theme.warn
      }
      PanelPill {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: "Add to dotfiles"
        onClicked: { dotAddProc.command = ["displayctl", "dotfiles-add", root.st.layout]; dotAddProc.running = true }
      }
    }

    BarText {
      visible: root.message !== ""
      text: root.message
      color: Theme.urgent
    }

    // --- confirm ------------------------------------------------------------------
    Rectangle {
      width: parent.width
      height: 40
      visible: root.countdown > 0
      color: Theme.selected
      border { width: 1; color: Theme.warn }
      BarText {
        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
        text: `Keep these settings?  ${root.countdown}s`
      }
      Row {
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        spacing: 6
        PanelPill { id: keepBtn; text: "Keep"; active: true; onClicked: root.keep() }
        PanelPill { id: revertBtn; text: "Revert"; onClicked: root.revert() }
      }
    }

    Rectangle {
      width: parent.width
      height: 40
      // Not while a newer change is unconfirmed: Save would store it.
      visible: root.askName && root.countdown === 0
      color: Theme.selected
      border { width: 1; color: Theme.accent }
      BarText {
        id: nameLabel
        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
        text: "Save these monitors as:"
      }
      TextInput {
        id: nameField
        anchors { left: nameLabel.right; leftMargin: 8; right: saveBtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        color: Theme.fg
        font { family: Theme.font; pixelSize: Theme.fontSize }
        validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9._-]+/ }
        onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
        onAccepted: if (text) root.saveAs(text)
      }
      PanelPill {
        id: saveBtn
        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
        text: "Save"
        onClicked: if (nameField.text) root.saveAs(nameField.text)
      }
    }
  }
}
