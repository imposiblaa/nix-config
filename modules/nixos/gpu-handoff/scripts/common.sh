# Shared helpers for the gpu-handoff scripts. Inlined into each script at build time.
# Settings come from /etc/gpu-handoff.conf, which the NixOS module writes:
#   GPU, VM_NAME, DESKTOP_USER, D3COLD_TIMEOUT, HEALTH_TIMEOUT

# The GPU_HANDOFF_* overrides exist only for the test harness (tests/simulate.py).
SYSFS="${GPU_HANDOFF_SYSFS:-/sys}"
DEVFS="${GPU_HANDOFF_DEVFS:-/dev}"
# shellcheck source=/dev/null
. "${GPU_HANDOFF_CONF:-/etc/gpu-handoff.conf}"

DEV="$SYSFS/bus/pci/devices/$GPU"
TAG="gpu-handoff"
LOCK="${GPU_HANDOFF_LOCK:-/run/gpu-handoff.lock}"

# gpu-to-vm and gpu-to-host never run at once (the release/end hook starts
# gpu-to-host asynchronously; a VM started again meanwhile must wait for it).
take_lock() {
  exec {lock_fd}>"$LOCK"
  flock -w 180 "$lock_fd" || die "Another GPU switch is still running; try again in a minute."
}

log() {
  echo "$TAG: $*" >&2
  logger -t "$TAG" -- "$*" 2>/dev/null || true
}

# Desktop notification to the logged-in user; never fails the caller.
notify() {
  local urgency="$1"
  shift
  local uid
  uid=$(id -u "$DESKTOP_USER" 2>/dev/null) || return 0
  [[ -S "/run/user/$uid/bus" ]] || return 0
  timeout 5 runuser -u "$DESKTOP_USER" -- env DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
    notify-send -a "GPU handoff" -u "$urgency" "RTX 4070" "$*" 2>/dev/null || true
}

die() {
  log "ERROR: $*"
  notify critical "$*"
  exit 1
}

need_root() {
  [[ $EUID -eq 0 || -n "${GPU_HANDOFF_SYSFS:-}" ]] || { echo "Run this as root (sudo $(basename "$0"))." >&2; exit 1; }
}

driver_of() {
  if [[ -e "$DEV/driver" ]]; then
    basename "$(readlink -f "$DEV/driver")"
  else
    echo none
  fi
}

iommu_group() {
  basename "$(readlink -f "$DEV/iommu_group")"
}

module_loaded() {
  [[ -d "$SYSFS/module/$1" ]]
}

module_refcnt() {
  cat "$SYSFS/module/$1/refcnt" 2>/dev/null || echo 0
}

nvidia_services=(nvidia-persistenced.service nvidia-powerd.service)

stop_nvidia_services() {
  local s
  for s in "${nvidia_services[@]}"; do
    if systemctl is-active --quiet "$s"; then
      log "stopping $s"
      systemctl stop "$s" || true
    fi
  done
}

start_nvidia_services() {
  local s
  for s in "${nvidia_services[@]}"; do
    if systemctl cat "$s" >/dev/null 2>&1 && systemctl is-enabled --quiet "$s" 2>/dev/null; then
      systemctl start "$s" || log "could not start $s"
    fi
  done
}

# Load order matters: nvidia first, uvm last.
load_nvidia_stack() {
  local m
  for m in nvidia nvidia_modeset nvidia_drm nvidia_uvm; do
    modprobe "$m" || return 1
  done
}

# Pass when the host NVIDIA driver answers within HEALTH_TIMEOUT seconds.
nvidia_healthy() {
  timeout "$HEALTH_TIMEOUT" nvidia-smi -L 2>/dev/null | grep '^GPU ' >/dev/null
}
