# gpu-status: who has the RTX 4070 right now.
drv=$(driver_of)
echo "GPU $GPU"
echo "  driver:       $drv"
echo "  power state:  $(cat "$DEV/power_state" 2>/dev/null || echo unknown)"
echo "  runtime PM:   $(cat "$DEV/power/runtime_status" 2>/dev/null || echo unknown)"
echo "  reset method: $(cat "$DEV/reset_method" 2>/dev/null || echo none)"
echo "  IOMMU group:  $(iommu_group)"
if command -v virsh >/dev/null; then
  # virsh prints an empty line on stdout when the VM doesn't exist.
  vm_state=$(virsh -c qemu:///system domstate "$VM_NAME" 2>/dev/null) || vm_state="not defined"
  echo "  VM $VM_NAME:     $vm_state"
fi
case "$drv" in
  nvidia) gpu-holders | sed 's/^/  /' || true ;;
  vfio-pci) echo "  On vfio-pci: the Windows VM can use it." ;;
esac
