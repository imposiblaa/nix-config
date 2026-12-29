/* x11-nudge: make an idle Xwayland let go of frames from windows that have closed.
 *
 * When an X11 app that drew on the 4070 closes, two leftovers can stay in
 * Xwayland, each with a reference to nvidia_drm:
 *   - the last frame it copied is still set as the texture to read from, until
 *     Xwayland copies something else;
 *   - a frame that was still in use when it was dropped is only closed by Mesa's
 *     Intel driver the next time another buffer is freed, a second or more later
 *     (zombie_list in iris_bufmgr.c).
 * With no X11 app running, neither ever happens. So: copy between two small
 * off-screen pixmaps, free them, and do it again a second later. Nothing is
 * drawn on screen and no window is opened.
 */
#include <X11/Xlib.h>
#include <unistd.h>

#define SIZE 512

int main(void) {
  Display *d = XOpenDisplay(NULL);
  if (!d) return 1;
  Window root = DefaultRootWindow(d);
  int depth = DefaultDepth(d, DefaultScreen(d));
  for (int i = 0; i < 3; i++) {
    if (i) usleep(1100 * 1000); /* the driver cleans up at most once per second */
    Pixmap a = XCreatePixmap(d, root, SIZE, SIZE, depth);
    Pixmap b = XCreatePixmap(d, root, SIZE, SIZE, depth);
    GC gc = XCreateGC(d, a, 0, NULL);
    XFillRectangle(d, a, gc, 0, 0, SIZE, SIZE);
    XCopyArea(d, a, b, gc, 0, 0, SIZE, SIZE, 0, 0);
    XSync(d, False);
    XFreeGC(d, gc);
    XFreePixmap(d, a);
    XFreePixmap(d, b);
    XSync(d, False);
  }
  XCloseDisplay(d);
  return 0;
}
