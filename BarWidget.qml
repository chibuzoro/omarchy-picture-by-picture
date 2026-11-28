import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Shows whether picture-by-picture is on, from the status file the Hyprland
// module writes, and turns it on or off when clicked.
BarWidget {
  id: root
  moduleName: "chibuzoro.picture-by-picture"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool pbp: false
  property bool unplugged: false
  property string side: "right"
  property int key: 0
  property string input: "HDMI"
  property string main: "DP"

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
  }

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy-pbp/status.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.read(text())
    onLoadFailed: root.read("")
    onFileChanged: reload()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // md-view_split_vertical and the pane's key while on; md-monitor_multiple while off.
    text: root.pbp ? "\u{F0BCC} " + root.key : "\u{F037A}"
    tooltipText: !root.pbp ? strings.t("tooltip.off").arg(root.input)
      : root.unplugged ? strings.t("tooltip.unplugged").arg(root.input)
      : strings.t("tooltip.on").arg(strings.t("side." + root.side)).arg(root.input).arg(root.key).arg(root.main)
    onPressed: function(mouseButton) {
      if (root.bar) root.bar.run("hyprctl dispatch 'pbp_keys.toggle()'")
    }
  }
}
