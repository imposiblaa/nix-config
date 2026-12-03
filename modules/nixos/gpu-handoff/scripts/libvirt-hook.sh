# libvirt qemu hook: args are <domain> <operation> <sub-operation>.
# prepare/begin runs before QEMU starts; a non-zero exit aborts the VM start.
# Never call virsh from here (libvirt would deadlock).
domain="${1:-}"
op="${2:-}/${3:-}"
[[ "$domain" == "$VM_NAME" ]] || exit 0

case "$op" in
  prepare/begin)
    gpu-to-vm || exit 1
    # The GPU must not lose power under Windows: block sleep and lid-close
    # suspend while the VM runs.
    # Transient units get only systemd's own bin/ in PATH on NixOS, so give
    # systemd-inhibit an absolute path; and check it actually holds the lock,
    # since systemd-run without --wait succeeds even when the command fails.
    systemd-run --unit=gpu-handoff-sleep-inhibit --collect --quiet \
      systemd-inhibit --what=sleep:handle-lid-switch --who="Windows VM" \
      --why="The RTX 4070 is attached to the Windows VM" --mode=block \
      "$(command -v sleep)" infinity || log "could not start the sleep inhibitor"
    sleep 0.5
    systemctl is-active --quiet gpu-handoff-sleep-inhibit.service ||
      log "sleep inhibitor is not running; don't suspend while Windows runs"
    ;;
  release/end)
    systemctl stop gpu-handoff-sleep-inhibit.service 2>/dev/null || true
    [[ "${RETURN_TO_HOST:-1}" == 1 ]] || exit 0 # gpu-vfio-at-boot: stay on vfio-pci
    # Waiting for D3cold takes a few seconds; don't hold libvirt up.
    # gpu-to-host and gpu-to-vm share a lock, so a VM started again meanwhile waits.
    systemd-run --unit="gpu-to-host-$(date +%s)" --collect --quiet gpu-to-host ||
      log "could not start gpu-to-host"
    ;;
esac
exit 0
