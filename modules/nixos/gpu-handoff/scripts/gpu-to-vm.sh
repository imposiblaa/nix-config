# gpu-to-vm [--kill]: hand the RTX 4070 from the host to vfio-pci, ready for the VM.
#
# Rule: the host nvidia driver is NEVER force-unbound through sysfs. If anything
# still holds the GPU, that unbind blocks forever (and NVIDIA bug #1374 can block
# it even after the holder exits). Instead: refuse when anything holds the GPU,
# then unload the whole NVIDIA module stack. `modprobe -r` refuses ("in use")
# rather than blocking, so every failure here is safe.

need_root
take_lock
kill_holders=0
[[ "${1:-}" == "--kill" ]] && kill_holders=1

[[ -e "$DEV" ]] || die "No PCI device at $GPU."

restore_host() {
  log "rolling back to the host driver"
  load_nvidia_stack || log "rollback: could not reload the NVIDIA modules"
  for node in "$DEV"/drm/card* "$DEV"/drm/renderD*; do
    if [[ -e "$node" ]]; then udevadm trigger --action=add "$node" || true; fi
  done
  start_nvidia_services
}

drv=$(driver_of)
case "$drv" in
  vfio-pci)
    log "already on vfio-pci"
    exit 0
    ;;
  nvidia | none) ;;
  *) die "Unexpected driver '$drv' on $GPU; not touching it." ;;
esac

if module_loaded nvidia; then
  # 1. Nothing may hold the GPU.
  holders_rc=0
  holders=$(gpu-holders) || holders_rc=$?
  if [[ $holders_rc -eq 2 ]]; then
    # Nothing to kill: a shared buffer, not a process. Unloading would only fail.
    echo "$holders" >&2
    die "The RTX 4070 is still in use by a frame the compositor kept from an nv app. Log out and back in, then try again."
  elif [[ $holders_rc -ne 0 ]]; then
    if [[ $kill_holders -eq 1 ]]; then
      log "closing GPU holders:"$'\n'"$holders"
      mapfile -t pids < <(echo "$holders" | awk 'NR>1 {print $1}')
      kill -TERM "${pids[@]}" 2>/dev/null || true
      sleep 3
      holders_rc=0
      holders=$(gpu-holders) || holders_rc=$?
      if [[ $holders_rc -eq 2 ]]; then
        echo "$holders" >&2
        die "Those apps are closed, but the compositor kept a frame one of them drew on the RTX 4070. Log out and back in, then try again."
      elif [[ $holders_rc -ne 0 ]]; then
        die "Still in use after SIGTERM:"$'\n'"$holders"
      fi
    else
      echo "$holders" >&2
      die "The RTX 4070 is in use; close these apps (or run: sudo gpu-to-vm --kill). $(echo "$holders" | awk 'NR>1 {print $3}' | xargs -r -n1 basename | sort -u | xargs)"
    fi
  fi

  # 2. Daemons that keep the device open.
  stop_nvidia_services

  # 3. Ask compositors (Aquamarine, KWin, Niri…) to drop the NVIDIA DRM nodes.
  for node in "$DEV"/drm/card* "$DEV"/drm/renderD*; do
    if [[ -e "$node" ]]; then udevadm trigger --action=remove "$node"; fi
  done
  udevadm settle --timeout=5 || true

  for _ in $(seq 1 25); do
    [[ "$(module_refcnt nvidia_drm)" == 0 && "$(module_refcnt nvidia_uvm)" == 0 ]] && break
    sleep 0.2
  done

  # 4. Unload in dependency order. Each step refuses (never hangs) if in use.
  for m in nvidia_uvm nvidia_drm nvidia_modeset i2c_nvidia_gpu; do
    if module_loaded "$m"; then
      modprobe -r "$m" || { restore_host; die "Could not unload $m (still in use)."; }
    fi
  done
  ok=0
  for _ in 1 2 3 4 5; do
    if modprobe -r nvidia 2>/dev/null; then ok=1; break; fi
    sleep 1
  done
  [[ $ok -eq 1 ]] || { restore_host; die "Could not unload nvidia (still in use)."; }
fi

# 5. The device must now be driverless. Never sysfs-unbind nvidia.
drv=$(driver_of)
[[ "$drv" == none ]] || die "Driver '$drv' is still bound after unloading; refusing to force-unbind it."

modprobe vfio-pci || die "Could not load vfio-pci."
echo vfio-pci > "$DEV/driver_override"
echo "$GPU" > "$SYSFS/bus/pci/drivers_probe" || die "vfio-pci refused the RTX 4070 (see dmesg)."

for _ in $(seq 1 20); do
  [[ "$(driver_of)" == vfio-pci ]] && break
  sleep 0.1
done
drv=$(driver_of)
[[ "$drv" == vfio-pci ]] || die "vfio-pci did not bind (driver: $drv)."
# Let vfio-pci power the idle GPU off (D3cold) after the VM: gpu-to-host's clean reset.
echo auto > "$DEV/power/control" 2>/dev/null || true

log "RTX 4070 is on vfio-pci (IOMMU group $(iommu_group))"
notify normal "Handed to the Windows VM."
