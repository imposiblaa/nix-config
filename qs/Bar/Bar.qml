import Quickshell

Scope {

  Variants {
    model: Quickshell.screens

    PanelWindow {
      required property var modelData

      screen:modelData

      anchors {
        top: true
      }

      implicitHeight: 30
      implicitWidth: 600

      Clock {
        anchors.centerIn: parent
      }
    }
  }
}