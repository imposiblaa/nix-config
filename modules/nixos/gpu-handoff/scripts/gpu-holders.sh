# gpu-holders: list processes holding the NVIDIA GPU.
# Exit 0 when nothing holds it, 1 when something does.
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

if [[ $found -eq 0 ]]; then
  echo "Nothing holds the NVIDIA GPU."
  exit 0
fi
exit 1
