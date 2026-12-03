// Lesson 7: writing back to a service. PwObjectTracker binds the default sink
// so its volume and mute can be changed (Pipewire objects are read-only
// until tracked). Click to mute, scroll to change volume.
import Quickshell.Services.Pipewire
import QtQuick
import ".."

BarText {
  readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null

  visible: audio !== null
  text: !audio ? "" : audio.muted ? "󰝟 muted" : "󰕾 " + Math.round(audio.volume * 100) + "%"
  color: audio?.muted ? Theme.dim : Theme.fg

  PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

  MouseArea {
    anchors.fill: parent
    onClicked: parent.audio.muted = !parent.audio.muted
    onWheel: wheel => {
      const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05
      parent.audio.volume = Math.max(0, Math.min(1, parent.audio.volume + step))
    }
  }
}
