# nv <command…>: run a program on the RTX 4070 (PRIME render offload).
# Everything else runs on the Intel iGPU, so the 4070 stays free for the VM.
if [[ $# -eq 0 ]]; then
  echo "usage: nv <command> [args…]" >&2
  exit 2
fi
drv=$(driver_of)
if [[ "$drv" != nvidia ]]; then
  echo "nv: the RTX 4070 is not on the host driver right now (driver: $drv; the Windows VM may have it). Running on Intel graphics." >&2
  exec "$@"
fi
export __NV_PRIME_RENDER_OFFLOAD=1
export __NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0
export __GLX_VENDOR_LIBRARY_NAME=nvidia
export __VK_LAYER_NV_optimus=NVIDIA_only
export __EGL_VENDOR_LIBRARY_FILENAMES=/run/opengl-driver/share/glvnd/egl_vendor.d/10_nvidia.json:/run/opengl-driver-32/share/glvnd/egl_vendor.d/10_nvidia.json
export VK_LOADER_DRIVERS_SELECT='*nvidia*'
exec "$@"
