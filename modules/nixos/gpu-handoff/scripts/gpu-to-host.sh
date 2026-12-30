# gpu-to-host: give the RTX 4070 back to the host NVIDIA driver after the VM.
#
# After Windows has used the GPU, it must be truly reset before the host driver
# starts it again (otherwise GSP firmware can refuse it: "WPR2 already up").
# On this laptop the cleanest reset is D3cold, where ACPI cuts the GPU's power:
# vfio-pci puts an idle device there by itself, so we wait for it, and fall back
# to a PCI reset.

need_root
take_lock
[[ -e "$DEV" ]] || die "No PCI device at $GPU."

vm_holds_gpu() { fuser "$DEVFS/vfio/$(iommu_group)" >/dev/null 2>&1; }

drv=$(driver_of)

if [[ "$drv" == nvidia ]]; then
  log "already on nvidia"
  start_nvidia_services
  exit 0
fi

if [[ "$drv" == vfio-pci ]]; then
  vm_holds_gpu && die "The VM still has the RTX 4070 open; shut Windows down first."
  # Runtime PM must be allowed for vfio-pci to power the GPU off.
  echo auto > "$DEV/power/control" 2>/dev/null || true

  reached=0
  for _ in $(seq 1 "$D3COLD_TIMEOUT"); do
    if [[ "$(cat "$DEV/power_state" 2>/dev/null)" == D3cold ]]; then reached=1; break; fi
    sleep 1
  done
  # Checked again: a VM may have opened the GPU while we waited.
  vm_holds_gpu && die "The VM opened the RTX 4070 again; leaving it on vfio-pci."
  if [[ $reached -eq 1 ]]; then
    log "GPU reached D3cold (power cut): clean reset"
  elif [[ -n "$(cat "$DEV/reset_method" 2>/dev/null)" ]]; then
    log "GPU did not reach D3cold in ${D3COLD_TIMEOUT}s (state: $(cat "$DEV/power_state" 2>/dev/null)); using PCI reset ($(cat "$DEV/reset_method"))"
    echo 1 > "$DEV/reset" || log "PCI reset failed"
  else
    log "no D3cold and no reset method; trying anyway"
  fi

  echo > "$DEV/driver_override"
  echo "$GPU" > "$SYSFS/bus/pci/drivers/vfio-pci/unbind"
  for _ in $(seq 1 20); do
    [[ "$(driver_of)" == none ]] && break
    sleep 0.1
  done
elif [[ "$drv" == none ]]; then
  echo > "$DEV/driver_override" 2>/dev/null || true
else
  die "Unexpected driver '$drv' on $GPU; not touching it."
fi

load_nvidia_stack || log "loading the NVIDIA modules failed"
# If nvidia was already loaded, modprobe didn't probe the now driverless GPU.
if [[ "$(driver_of)" == none ]]; then echo "$GPU" > "$SYSFS/bus/pci/drivers_probe" 2>/dev/null || true; fi

if ! nvidia_healthy; then
  log "NVIDIA driver did not come up; trying one PCI remove/rescan"
  log "dmesg: $(dmesg | grep -E 'NVRM|nvidia' | tail -5 | tr '\n' ' ')"
  for m in nvidia_uvm nvidia_drm nvidia_modeset nvidia; do
    module_loaded "$m" && { modprobe -r "$m" || true; }
  done
  if ! module_loaded nvidia; then
    echo 1 > "$DEV/remove"
    sleep 1
    echo 1 > "$SYSFS/bus/pci/rescan"
    sleep 2
    load_nvidia_stack || true
  fi
  nvidia_healthy || die "The RTX 4070 did not come back to Linux. Linux keeps running on Intel graphics; reboot to recover the 4070."
fi

start_nvidia_services
log "RTX 4070 is back on the host NVIDIA driver"
notify normal "Back on Linux."
