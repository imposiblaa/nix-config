# release-x11-frames: ask every running Xwayland to let go of frames from windows
# that have closed (see x11-nudge.c for why it keeps them). Harmless to running
# X11 apps. Runs as root or as the desktop user.
for pid in $(pgrep -x Xwayland || true); do
  uid=$(stat -c %u "/proc/$pid" 2>/dev/null) || continue
  display=$(tr '\0' '\n' < "/proc/$pid/cmdline" 2>/dev/null | grep -m1 -E '^:[0-9]+$') || continue
  # Xwayland only lets in its own user.
  if [[ $uid -eq $EUID ]]; then
    DISPLAY="$display" timeout 10 x11-nudge || true
  elif [[ $EUID -eq 0 ]]; then
    DISPLAY="$display" timeout 10 setpriv --reuid "$uid" --regid "$(id -g "$uid")" --clear-groups "$(command -v x11-nudge)" || true
  fi
done
