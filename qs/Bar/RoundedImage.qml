import QtQuick
import qs

// An image with real rounded corners, cropped to fill. Drawn on a Canvas rather than with a shader, so it also renders where
// ClippingRectangle can't (software rendering). Cheap enough for thumbnails: the source is decoded at thumbnail size.
Item {
  id: root

  property url source
  property real radius: 8
  property color fallback: Theme.bg2
  readonly property bool ready: img.status === Image.Ready

  Image {
    id: img
    visible: false
    source: root.source
    asynchronous: true
    // decode small, wallpapers are huge
    sourceSize.width: Math.max(1, Math.ceil(root.width * 2))
    sourceSize.height: Math.max(1, Math.ceil(root.height * 2))
    onStatusChanged: canvas.requestPaint()
    onImplicitWidthChanged: canvas.requestPaint()
    onImplicitHeightChanged: canvas.requestPaint()
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    renderTarget: Canvas.Image
    onAvailableChanged: if (available) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      const ctx = getContext("2d");
      const w = width, h = height, r = Math.min(root.radius, w / 2, h / 2);
      ctx.reset();
      ctx.clearRect(0, 0, w, h);
      // clip to a rounded rectangle, then draw
      ctx.beginPath();
      ctx.moveTo(r, 0);
      ctx.arcTo(w, 0, w, h, r);
      ctx.arcTo(w, h, 0, h, r);
      ctx.arcTo(0, h, 0, 0, r);
      ctx.arcTo(0, 0, w, 0, r);
      ctx.closePath();
      ctx.clip();
      if (img.status === Image.Ready && img.implicitWidth > 0) {
        // crop to fill
        const iw = img.implicitWidth, ih = img.implicitHeight;
        const scale = Math.max(w / iw, h / ih);
        const dw = iw * scale, dh = ih * scale;
        ctx.drawImage(img, (w - dw) / 2, (h - dh) / 2, dw, dh);
      } else {
        ctx.fillStyle = root.fallback;
        ctx.fillRect(0, 0, w, h);
      }
    }
  }
}
