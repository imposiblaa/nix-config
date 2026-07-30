// Generated from SVG file battery.svg
import QtQuick
import QtQuick.VectorImage
import QtQuick.VectorImage.Helpers
import QtQuick.Shapes
import QtQuick.Effects
import qs

Item {
  id: icRoot

  required property color innerColor
  required property color outerColor
  required property real level

  implicitWidth: 560
  implicitHeight: 269

  component AnimationsInfo : QtObject
  {
    property bool paused: false
    property int loops: 1
    signal restart()
  }
  property AnimationsInfo animations : AnimationsInfo {}
  objectName: "svg1"

  Shape {
    anchors.centerIn: parent
    anchors.fill: parent
    fillMode: Shape.PreserveAspectFit
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      id: _qt_node2_fill_stroke
      objectName: "svg_path:path19"
      strokeWidth: 0.0
      capStyle: ShapePath.FlatCap
      joinStyle: ShapePath.MiterJoin
      miterLimit: 4
      fillRule: ShapePath.WindingFill
      fillGradient: LinearGradient {
        x1: 15;
        y1: 0;
        x2: 140;
        y2: 0
        GradientStop { position: icRoot.level+0.1; color: "transparent" }
        GradientStop { position: icRoot.level; color: Qt.alpha(icRoot.innerColor, 0.7) }
      }
      PathSvg { path: "M 19.6016 10.1738 C 14.1237 10.1738 10.1738 14.1237 10.1738 19.6016 L 10.1738 56.457 C 10.1738 61.9349 14.1237 65.8848 19.6016 65.8848 L 128.631 65.8848 C 134.109 65.8848 138.059 61.9349 138.059 56.457 L 138.059 19.6016 C 138.059 14.1237 134.109 10.1738 128.631 10.1738 L 19.6016 10.1738 " }
    }

    ShapePath {
      id: _qt_node4_fill_stroke
      objectName: "svg_path:rect18"
      strokeColor: "transparent"
      fillColor: Qt.alpha(icRoot.outerColor, 0.7) 
      fillRule: ShapePath.WindingFill
      PathSvg { path: "M 19.6009 0 C 8.74198 0 0 8.74198 0 19.6009 L 0 56.457 C 0 67.3159 8.74198 76.0579 19.6009 76.0579 L 128.631 76.0579 C 139.49 76.0579 148.232 67.3159 148.232 56.457 L 148.232 54.3719 L 151.573 54.3719 C 155.226 54.3719 158.187 51.4104 158.187 47.7573 L 158.187 28.3006 C 158.187 24.6475 155.226 21.686 151.573 21.686 L 148.232 21.686 L 148.232 19.6009 C 148.232 8.74198 139.49 0 128.631 0 L 19.6009 0 M 19.6014 6.29471 L 128.631 6.29471 C 136.118 6.29471 141.938 12.1141 141.938 19.6014 L 141.938 56.457 C 141.938 63.9443 136.118 69.7637 128.631 69.7637 L 19.6014 69.7637 C 12.1141 69.7637 6.29471 63.9443 6.29471 56.457 L 6.29471 19.6014 C 6.29471 12.1141 12.1141 6.29471 19.6014 6.29471 " }
    }
  }
}
