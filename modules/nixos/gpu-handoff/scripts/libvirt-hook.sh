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
    systemd-run --unit=gpu-handoff-sleep-inhibit --collect --quiet \
      systemd-inhibit --what=sleep:handle-lid-switch --who="Windows VM" \
      --why="The RTX 4070 is attached to the Windows VM" --mode=block \
      sleep infinity || log "could not start the sleep inhibitor"
    ;;
  release/end)
    systemctl stop gpu-handoff-sleep-inhibit.service 2>/dev/null || true
    # Waiting for D3cold takes a few seconds; don't hold libvirt up.
    systemd-run --unit="gpu-to-host-$(date +%s)" --collect --quiet gpu-to-host ||
      log "could not start gpu-to-host"
    ;;
esac
exit 0
