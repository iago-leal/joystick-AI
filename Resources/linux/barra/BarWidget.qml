import QtQuick
import Quickshell
import qs.Commons as Commons
import qs.Ui

// Controller icon and battery. Left click opens the shortcuts editor; right click turns the app on or off.
BarWidget {
  id: root
  moduleName: "iagoleal.joystick-ai"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property alias link: link

  AppLink { id: link }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: {
      if (link.invalidConfig) return "󰀦"
      if (link.percent < 0 || !link.controller || root.vertical) return "󰊖"
      return (link.charging ? "󰊖󱐋 " : "󰊖 ") + Commons.I18n.formatNumber(link.percent) + "%"
    }
    dimmed: !link.controller && !link.invalidConfig
    active: link.low || link.invalidConfig
    tooltipText: link.statusText
    onPressed: function(mouseButton) {
      if (!root.bar) return
      if (mouseButton === Qt.RightButton) root.bar.run("systemctl --user " + (link.running ? "stop" : "start") + " joystick-ai")
      else if (mouseButton === Qt.LeftButton) root.bar.run("\"$HOME/.local/bin/joystick-ai-editor\"")
    }
  }
}
