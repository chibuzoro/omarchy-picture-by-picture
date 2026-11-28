import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Ui

// Picture-by-picture on the bar: a button that turns it on and off and, while
// it is on, the pane's workspaces in a row built like Omarchy's own workspace
// row (numbers, half-faded when empty, the shown one drawn as a square, click
// to go there, scroll to move along). All of it comes from the status file the
// Hyprland module writes.
BarWidget {
  id: root
  moduleName: "chibuzoro.picture-by-picture"

  property bool pbp: false
  property bool unplugged: false
  property string side: "right"
  property int key: 0
  property string input: "HDMI"
  property string main: "DP"
  // [{ index: 1..10 (the Super + 1..0 key), occupied: bool }]
  property var keys: []

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // A connector name prefix; anything else falls back.
  function connector(value, fallback) {
    var text = String(value || "")
    return /^[A-Za-z-]{1,16}$/.test(text) ? text : fallback
  }

  function read(text) {
    var parsed = {}
    try { parsed = JSON.parse(text) } catch (e) { parsed = {} }
    root.pbp = parsed.pbp === true
    root.unplugged = parsed.cause === "unplugged"
    root.side = parsed.side === "left" ? "left" : "right"
    var k = Number(parsed.key)
    root.key = Number.isInteger(k) && k >= 0 && k <= 9 ? k : 0
    root.input = connector(parsed.input, "HDMI")
    root.main = connector(parsed.main, "DP")
    var next = []
    var list = Array.isArray(parsed.keys) ? parsed.keys.slice(0, 10) : []
    for (var i = 0; i < list.length; i++) {
      var index = Number(list[i] && list[i].index)
      if (Number.isInteger(index) && index >= 1 && index <= 10)
        next.push({ index: index, occupied: list[i].occupied === true })
    }
    root.keys = root.pbp ? next : []
  }

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy-pbp/status.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.read(text())
    onLoadFailed: root.read("")
    onFileChanged: reload()
  }

  // The key's digit: Super + 0 is the tenth.
  function label(index) {
    return index === 10 ? "0" : String(index)
  }

  function showKey(index) {
    Hyprland.dispatch("pbp_keys.workspace[" + index + "]()")
  }

  // A wheel notch moves one entry along the row, holding at either end.
  property real wheelAccumulator: 0

  function scrollKeys(delta) {
    var wheel = Util.wheelSteps(root.wheelAccumulator, delta)
    root.wheelAccumulator = wheel.remainder
    if (wheel.steps === 0 || root.keys.length === 0) return
    var current = -1
    for (var i = 0; i < root.keys.length; i++) {
      if (root.keys[i].index % 10 === root.key) current = i
    }
    if (current === -1) return
    var target = Util.clamp(current - wheel.steps, 0, root.keys.length - 1)
    if (target !== current) root.showKey(root.keys[target].index)
  }

  readonly property real trailingGap: root.vertical ? 0 : Style.spaceReal(1.5)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : root.keys.length + 1
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    WidgetButton {
      id: button
      bar: root.bar
      // md-view_split_vertical while on; md-monitor_multiple while off.
      text: root.pbp ? "\u{F0BCC}" : "\u{F037A}"
      tooltipText: !root.pbp ? strings.t("tooltip.off").arg(root.input)
        : root.unplugged ? strings.t("tooltip.unplugged").arg(root.input)
        : strings.t("tooltip.on").arg(strings.t("side." + root.side)).arg(root.input).arg(root.key).arg(root.main)
      onPressed: function(mouseButton) {
        Hyprland.dispatch("pbp_keys.toggle()")
      }
    }

    Repeater {
      model: root.keys

      WidgetButton {
        required property var modelData

        readonly property bool shown: modelData.index % 10 === root.key

        bar: root.bar
        text: shown ? "󱓻" : root.label(modelData.index)
        opacity: modelData.occupied || shown ? 1 : 0.5
        horizontalMargin: 6
        verticalPadding: 6
        fixedWidth: root.vertical ? root.barSize : Style.space(20)
        fixedHeight: root.barSize
        tooltipText: strings.t("tooltip.key").arg(root.input).arg(root.label(modelData.index))
        onPressed: function() {
          if (!shown) root.showKey(modelData.index)
        }
        onWheelMoved: function(delta) { root.scrollKeys(delta) }
      }
    }
  }
}
