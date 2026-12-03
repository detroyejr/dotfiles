import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Item {
  id: root

  property string splashText: ""
  property color accentColor: "white"

  function refreshSplash() {
    if (!splashProc.running) splashProc.running = true
  }

  Process {
    id: splashProc
    command: ["hyprctl", "splash"]
    stdout: StdioCollector {
      onStreamFinished: root.splashText = String(text || "").trim()
    }
    onExited: (exitCode) => {
      if (exitCode !== 0) root.splashText = ""
    }
  }

  Process {
    id: accentProc
    command: ["omarchy-theme-color", "accent"]
    stdout: StdioCollector {
      onStreamFinished: {
        const value = String(text || "").trim()
        if (value !== "") root.accentColor = value
      }
    }
  }

  Component.onCompleted: {
    refreshSplash()
    accentProc.running = true
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: panel
      required property var modelData

      screen: modelData
      visible: root.splashText !== ""
      color: "transparent"
      anchors { top: true; bottom: true; left: true; right: true }

      WlrLayershell.namespace: "omarchy-splash"
      // Bottom keeps the quote at the desktop level: above the wallpaper
      // (its own background layer) but beneath app windows, which cover it
      // the way they cover the desktop itself.
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore
      // This full-screen decorative layer must not intercept pointer input
      // intended for the wallpaper's double-click handler.
      mask: Region { }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        color: root.accentColor
        font.family: "Sans"
        font.pixelSize: Math.max(12, Math.round(parent.height / 76))
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignBottom
        textFormat: Text.PlainText
        text: root.splashText
        style: Text.Outline
        styleColor: Qt.rgba(0, 0, 0, 0.35)
      }
    }
  }
}
