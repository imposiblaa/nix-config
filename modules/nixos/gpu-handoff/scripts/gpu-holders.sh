# gpu-holders: list processes holding the NVIDIA GPU.
# Exit 0 when nothing holds it, 1 when a process has it open, 2 when no process
# has it open but nvidia_drm is still referenced (a shared buffer the 4070
# rendered, kept after its window closed; no fd shows it). Xwayland does that
# with the last frames of an X11 app, so it's asked to let go of them first.
# nvidia-persistenced is ignored: gpu-to-vm stops it itself.

nodes=()
candidates=("$DEVFS"/nvidia* "$DEVFS/dri/by-path/pci-$GPU-card" "$DEVFS/dri/by-path/pci-$GPU-render")
for d in "$DEV"/drm/card* "$DEV"/drm/renderD*; do
  if [[ -e "$d" ]]; then candidates+=("$DEVFS/dri/$(basename "$d")"); fi
done
for n in "${candidates[@]}"; do
  if [[ -e "$n" ]]; then nodes+=("$n"); fi
done

if [[ ${#nodes[@]} -eq 0 ]]; then
  echo "No NVIDIA device nodes (driver: $(driver_of)); nothing holds the GPU."
  exit 0
fi

mapfile -t pids < <(fuser "${nodes[@]}" 2>/dev/null | tr -s ' ' '\n' | grep -E '^[0-9]+$' | sort -un)

found=0
for pid in "${pids[@]}"; do
  comm=$(ps -o comm= -p "$pid" 2>/dev/null) || continue
  [[ "$comm" == nvidia-persiste* ]] && continue
  if [[ $found -eq 0 ]]; then
    printf '%-8s %-12s %s\n' PID USER COMMAND
    found=1
  fi
  { ps -ww -o pid=,user=,args= -p "$pid" || true; } | awk '{printf "%-8s %-12s ", $1, $2; $1=$2=""; sub(/^  /,""); print}'
done

if [[ $found -eq 1 ]]; then exit 1; fi

# Nothing has a device node open. A buffer the 4070 rendered can still pin
# nvidia_drm through dma-buf (Xwayland or the compositor imported it on Intel). A
# window that just closed releases it within moments, so give it a second; then
# get Xwayland to drop leftovers it would otherwise keep while idle.
frames_gone() {
  local _
  for _ in $(seq 1 "$1"); do
    [[ "$(module_refcnt nvidia_drm)" == 0 ]] && return 0
    sleep 0.2
  done
  return 1
}
if module_loaded nvidia_drm; then
  frames_gone 5 || { release-x11-frames; frames_gone 10 || true; }
  refs=$(module_refcnt nvidia_drm)
  if [[ "$refs" != 0 ]]; then
    echo "No app has the NVIDIA GPU open, but nvidia_drm is still in use ($refs reference(s))."
    echo "The compositor is most likely keeping a frame from a window the 4070 drew,"
    echo "and asking Xwayland to release its own didn't free it."
    echo "Log out and back in to release it."
    exit 2
  fi
fi

echo "Nothing holds the NVIDIA GPU."
exit 0
