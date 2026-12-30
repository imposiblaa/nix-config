#!/usr/bin/env python3
"""Run the gpu-handoff scripts against a simulated kernel.

No GPU, root or VM needed: a fake sysfs/devfs tree plus stub commands
(modprobe, fuser, udevadm, systemctl, nvidia-smi...) model how the real kernel
and NVIDIA driver behave, including the failure modes the scripts must survive:
apps holding the GPU, a module that refuses to unload, a GPU that won't come
back. It checks the scripts' control flow, not the real hardware.

    python3 tests/simulate.py            # run every scenario
"""
import fcntl, json, os, shutil, signal, subprocess, sys, tempfile, threading, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPTS = HERE.parent / "scripts"
GPU = "0000:01:00.0"
GROUP = "18"
MODULES = ["nvidia", "nvidia_modeset", "nvidia_drm", "nvidia_uvm"]
DEPS = {"nvidia_modeset": ["nvidia"], "nvidia_drm": ["nvidia_modeset", "nvidia"], "nvidia_uvm": ["nvidia"]}


class FileLock:
    def __init__(self, root):
        self.path = Path(root) / "state.lock"
    def __enter__(self):
        self.f = open(self.path, "a")
        fcntl.flock(self.f, fcntl.LOCK_EX)
    def __exit__(self, *a):
        fcntl.flock(self.f, fcntl.LOCK_UN)
        self.f.close()


class Sim:
    def __init__(self, **opts):
        self.root = Path(tempfile.mkdtemp(prefix="gpusim-"))
        self.sys = self.root / "sys"
        self.dev = self.root / "dev"
        self.bin = self.root / "bin"
        self.state_file = self.root / "state.json"
        self.root.mkdir(exist_ok=True)
        self.state = {
            "loaded": list(MODULES),
            "holders": [],            # pids holding /dev/nvidia*
            "stuck_ref": opts.get("stuck_ref", False),   # nvidia refcnt never drops
            "buffer_ref": opts.get("buffer_ref", False), # compositor keeps a dma-buf: nvidia_drm pinned, no fd
            "x11_ref": opts.get("x11_ref", False),       # same, but Xwayland keeps it: goes away when nudged
            "vm_running": False,
            "d3cold_ok": opts.get("d3cold_ok", True),
            "bad_inits": opts.get("bad_inits", 0),       # failed GPU inits before one works
            "healthy": True,
            "services": {"nvidia-persistenced.service": True},
            "calls": [],
        }
        self._build_tree()
        self._write_stubs()
        self.save()
        self.stop = False
        self.kernel = threading.Thread(target=self._kernel_loop, daemon=True)
        self.kernel.start()

    # ---------- fake tree ----------
    def _build_tree(self):
        d = self.sys / "bus/pci/devices" / GPU
        (d / "drm").mkdir(parents=True)
        for drv in ["nvidia", "vfio-pci"]:
            (self.sys / "bus/pci/drivers" / drv).mkdir(parents=True)
            (self.sys / "bus/pci/drivers" / drv / "unbind").write_text("")
        (self.sys / "bus/pci/drivers_probe").write_text("")
        (self.sys / "bus/pci/rescan").write_text("")
        g = self.sys / "kernel/iommu_groups" / GROUP
        g.mkdir(parents=True)
        (d / "iommu_group").symlink_to(g)
        for f, v in {"driver_override": "(null)\n", "power_state": "D0\n", "reset_method": "bus\n", "reset": "", "remove": ""}.items():
            (d / f).write_text(v)
        (d / "power").mkdir()
        (d / "power/runtime_status").write_text("active\n")
        (self.dev / "vfio").mkdir(parents=True)
        (self.dev / "vfio" / GROUP).write_text("")
        (self.dev / "dri/by-path").mkdir(parents=True)
        for m in MODULES:
            self._mod_dir(m, True)
        self._bind("nvidia")
        self._drm_nodes(True)
        (self.dev / "nvidiactl").write_text("")
        (self.dev / "nvidia0").write_text("")
        (self.root / "gpu-handoff.conf").write_text(
            f"GPU={GPU}\nVM_NAME=win11\nDESKTOP_USER=nobody\nD3COLD_TIMEOUT=3\nHEALTH_TIMEOUT=2\n")

    def devdir(self):
        return self.sys / "bus/pci/devices" / GPU

    def _mod_dir(self, m, present):
        p = self.sys / "module" / m
        if present:
            p.mkdir(parents=True, exist_ok=True)
            (p / "refcnt").write_text("0\n")
        elif p.exists():
            shutil.rmtree(p)

    def _bind(self, drv):
        link = self.devdir() / "driver"
        if link.is_symlink():
            link.unlink()
        if drv:
            link.symlink_to(self.sys / "bus/pci/drivers" / drv)

    def driver(self):
        link = self.devdir() / "driver"
        return os.path.basename(os.readlink(link)) if link.is_symlink() else "none"

    def _drm_nodes(self, present):
        for n, bp in [("card1", "card"), ("renderD129", "render")]:
            node = self.devdir() / "drm" / n
            byp = self.dev / "dri/by-path" / f"pci-{GPU}-{bp}"
            real = self.dev / "dri" / n
            if present:
                node.mkdir(exist_ok=True)
                byp.write_text("")
                real.write_text("")
            else:
                if node.exists(): node.rmdir()
                if byp.exists(): byp.unlink()
                if real.exists(): real.unlink()

    def load(self):
        with open(self.state_file) as f:
            self.state = json.load(f)

    def save(self):
        tmp = self.state_file.with_suffix(".tmp")
        with open(tmp, "w") as f:
            json.dump(self.state, f)
        os.replace(tmp, self.state_file)

    def set(self, **kv):
        with FileLock(self.root):
            self.load()
            self.state.update(kv)
            self.save()

    # ---------- "kernel": reacts to sysfs writes ----------
    def _kernel_loop(self):
        d = self.devdir()
        vfio_idle_since = None
        while not self.stop:
            with FileLock(self.root):
                self.load()
                probe = self.sys / "bus/pci/drivers_probe"
                if probe.read_text().strip():
                    probe.write_text("")
                    ov = (d / "driver_override").read_text().strip()
                    if self.driver() == "none" and ov == "vfio-pci" and "vfio_pci" in self.state["loaded"]:
                        self._bind("vfio-pci")
                        (d / "power_state").write_text("D0\n")
                unb = self.sys / "bus/pci/drivers/vfio-pci/unbind"
                if unb.read_text().strip():
                    unb.write_text("")
                    if self.driver() == "vfio-pci":
                        self._bind(None)
                        (d / "power_state").write_text("D0\n")
                ov_file = d / "driver_override"
                if ov_file.exists() and ov_file.read_text() in ("\n", ""):
                    ov_file.write_text("(null)\n")
                if (d / "reset").read_text().strip():
                    (d / "reset").write_text("")
                    self.state["calls"].append("pci-reset")
                if (d / "remove").read_text().strip():
                    (d / "remove").write_text("")
                    self.state["calls"].append("pci-remove")
                    self._bind(None)
                rescan = self.sys / "bus/pci/rescan"
                if rescan.read_text().strip():
                    rescan.write_text("")
                    self.state["calls"].append("pci-rescan")
                    (d / "driver_override").write_text("(null)\n")
                # vfio-pci runtime PM: idle device drops to D3cold after a moment
                if self.driver() == "vfio-pci" and not self.state["vm_running"]:
                    vfio_idle_since = vfio_idle_since or time.time()
                    if self.state["d3cold_ok"] and time.time() - vfio_idle_since > 1:
                        (d / "power_state").write_text("D3cold\n")
                else:
                    vfio_idle_since = None
                # holders that exited release their references
                self.state["holders"] = [p for p in self.state["holders"] if _alive(p)]
                self._refcnts()
                self.save()
            time.sleep(0.05)

    def _refcnts(self):
        loaded = self.state["loaded"]
        for m in loaded:
            users = sum(1 for o in loaded if m in DEPS.get(o, []))
            if m == "nvidia":
                users += len(self.state["holders"]) + (1 if self.state["stuck_ref"] else 0)
                users += 1 if self.state["services"].get("nvidia-persistenced.service") else 0
            if m == "nvidia_drm" and (self.state.get("buffer_ref") or self.state.get("x11_ref")):
                users += 1
            p = self.sys / "module" / m / "refcnt"
            if p.parent.exists():
                p.write_text(f"{users}\n")

    # ---------- stubs ----------
    def _write_stubs(self):
        self.bin.mkdir()
        for name in ["modprobe", "fuser", "udevadm", "systemctl", "nvidia-smi", "logger",
                     "runuser", "notify-send", "systemd-run", "dmesg", "release-x11-frames"]:
            p = self.bin / name
            p.write_text(f"#!/bin/sh\nexec {sys.executable} {Path(__file__).resolve()} --stub {self.root} {name} \"$@\"\n")
            p.chmod(0o755)

    def run(self, script, *args, env_extra=None):
        text = "#!/usr/bin/env bash\nset -o errexit -o nounset -o pipefail\n" + \
            (SCRIPTS / "common.sh").read_text() + (SCRIPTS / f"{script}.sh").read_text()
        path = self.bin / script
        path.write_text(text)
        path.chmod(0o755)
        for helper in ["gpu-holders", "gpu-to-vm", "gpu-to-host"]:
            hp = self.bin / helper
            if not hp.exists():
                hp.write_text("#!/usr/bin/env bash\nset -o errexit -o nounset -o pipefail\n" +
                              (SCRIPTS / "common.sh").read_text() + (SCRIPTS / f"{helper}.sh").read_text())
                hp.chmod(0o755)
        env = dict(os.environ, PATH=f"{self.bin}:{os.environ['PATH']}",
                   GPU_HANDOFF_SYSFS=str(self.sys), GPU_HANDOFF_DEVFS=str(self.dev),
                   GPU_HANDOFF_CONF=str(self.root / "gpu-handoff.conf"),
                   GPU_HANDOFF_LOCK=str(self.root / "gpu-handoff.lock"))
        env.update(env_extra or {})
        r = subprocess.run([str(path), *args], env=env, capture_output=True, text=True, timeout=60)
        time.sleep(0.15)
        with FileLock(self.root):
            self.load()
        return r

    def close(self):
        self.stop = True
        self.kernel.join()
        for p in self.state["holders"]:
            try: os.kill(p, signal.SIGKILL)
            except ProcessLookupError: pass
        shutil.rmtree(self.root)


def _alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    try:  # reap zombies we spawned
        os.waitpid(pid, os.WNOHANG)
        os.kill(pid, 0)
    except ChildProcessError:
        pass
    except ProcessLookupError:
        return False
    st = Path(f"/proc/{pid}/stat")
    return st.exists() and st.read_text().split()[2] != "Z"


# ---------- stub implementations (run as separate processes) ----------
def stub(root, name, args):
    root = Path(root)
    sf = root / "state.json"
    lock = FileLock(root)
    lock.__enter__()
    st = json.loads(sf.read_text())
    sysd, devd = root / "sys", root / "dev"
    d = sysd / "bus/pci/devices" / GPU
    st["calls"].append(" ".join([name, *args]))

    def save():
        tmp = sf.with_suffix(".tmp")
        tmp.write_text(json.dumps(st))
        os.replace(tmp, sf)

    def drv():
        l = d / "driver"
        return os.path.basename(os.readlink(l)) if l.is_symlink() else "none"

    def bind(x):
        l = d / "driver"
        if l.is_symlink(): l.unlink()
        if x: l.symlink_to(sysd / "bus/pci/drivers" / x)

    def nodes(present):
        for n, bp in [("card1", "card"), ("renderD129", "render")]:
            node, byp, real = d / "drm" / n, devd / "dri/by-path" / f"pci-{GPU}-{bp}", devd / "dri" / n
            if present:
                node.mkdir(exist_ok=True); byp.write_text(""); real.write_text("")
            else:
                if node.exists(): node.rmdir()
                if byp.exists(): byp.unlink()
                if real.exists(): real.unlink()

    rc = 0
    if name == "modprobe":
        remove = args and args[0] == "-r"
        mods = [a for a in args if not a.startswith("-")]
        for m in mods:
            m = m.replace("-", "_")
            if remove:
                if m not in st["loaded"]:
                    continue
                users = sum(1 for o in st["loaded"] if m in DEPS.get(o, []))
                if m == "nvidia":
                    st["holders"] = [p for p in st["holders"] if _alive(p)]
                    users += len(st["holders"]) + (1 if st["stuck_ref"] else 0)
                    users += 1 if st["services"].get("nvidia-persistenced.service") else 0
                if m == "nvidia_drm" and (st.get("buffer_ref") or st.get("x11_ref")):
                    users += 1
                if users:
                    print(f"modprobe: FATAL: Module {m} is in use.", file=sys.stderr); rc = 1; break
                st["loaded"].remove(m)
                shutil.rmtree(sysd / "module" / m, ignore_errors=True)
                if m == "nvidia" and drv() == "nvidia": bind(None)
                if m == "nvidia_drm": nodes(False)
            else:
                for dep in DEPS.get(m, []):
                    if dep not in st["loaded"]:
                        st["loaded"].append(dep); (sysd / "module" / dep).mkdir(parents=True, exist_ok=True)
                if m not in st["loaded"]:
                    st["loaded"].append(m)
                    (sysd / "module" / m).mkdir(parents=True, exist_ok=True)
                    (sysd / "module" / m / "refcnt").write_text("0\n")
                if m == "nvidia":
                    ov = (d / "driver_override").read_text().strip()
                    if drv() == "none" and ov in ("(null)", ""):
                        bind("nvidia")
                        if st["bad_inits"] > 0:
                            st["bad_inits"] -= 1; st["healthy"] = False
                        else:
                            st["healthy"] = True
                if m == "nvidia_drm" and drv() == "nvidia": nodes(True)
    elif name == "fuser":
        targets = [a for a in args if not a.startswith("-")]
        pids = []
        if any(f"/vfio/" in t for t in targets) and st["vm_running"]:
            pids = [1]
        if any("nvidia" in t or "/dri/" in t for t in targets):
            pids += [p for p in st["holders"] if _alive(p)]
        if pids:
            print(" ".join(str(p) for p in pids)); rc = 0
        else:
            rc = 1
    elif name == "systemctl":
        verb = args[0] if args else ""
        unit = next((a for a in args[1:] if not a.startswith("-")), "")
        if verb == "is-active": rc = 0 if st["services"].get(unit) else 3
        elif verb == "stop": st["services"][unit] = False
        elif verb == "start": st["services"][unit] = True
        elif verb == "cat": rc = 0 if unit in st["services"] else 1
        elif verb == "is-enabled": rc = 0 if unit in st["services"] else 1
    elif name == "nvidia-smi":
        if drv() == "nvidia" and st["healthy"] and "nvidia" in st["loaded"]:
            print("GPU 0: NVIDIA GeForce RTX 4070 Laptop GPU (UUID: GPU-sim)")
        else:
            print("No devices were found"); rc = 6
    elif name == "release-x11-frames":
        st["x11_ref"] = False
    elif name == "dmesg":
        print("NVRM: simulated")
    save()
    lock.__exit__()
    return rc


# ---------- scenarios ----------
def holder_proc():
    return subprocess.Popen(["sleep", "300"]).pid


def check(cond, msg):
    if not cond:
        raise AssertionError(msg)


def scenario_happy():
    s = Sim()
    try:
        r = s.run("gpu-to-vm")
        check(r.returncode == 0, f"to-vm failed: {r.stderr}")
        check(s.driver() == "vfio-pci", f"driver {s.driver()}")
        check(not any(m in s.state["loaded"] for m in MODULES), f"nvidia modules left: {s.state['loaded']}")
        check(not s.state["services"]["nvidia-persistenced.service"], "persistenced still running")
        check(not any("unbind" in c and "nvidia" in c for c in s.state["calls"]), "nvidia was sysfs-unbound")
        r = s.run("gpu-to-vm")
        check(r.returncode == 0 and "already" in r.stderr, "to-vm not idempotent")
        r = s.run("gpu-to-host")
        check(r.returncode == 0, f"to-host failed: {r.stderr}")
        check(s.driver() == "nvidia", f"driver {s.driver()}")
        check("D3cold" in r.stderr, "did not wait for D3cold")
        check(s.state["services"]["nvidia-persistenced.service"], "persistenced not restarted")
        r = s.run("gpu-to-host")
        check(r.returncode == 0 and "already" in r.stderr, "to-host not idempotent")
    finally:
        s.close()


def scenario_holder_refuses():
    s = Sim()
    try:
        pid = holder_proc()
        s.set(holders=[pid])
        time.sleep(0.2)
        r = s.run("gpu-to-vm")
        check(r.returncode != 0, "to-vm should refuse while the GPU is held")
        check(s.driver() == "nvidia", f"driver changed to {s.driver()}")
        check(all(m in s.state["loaded"] for m in MODULES), "modules were unloaded")
        check("sleep" in r.stderr, f"holder not named: {r.stderr}")
        os.kill(pid, signal.SIGKILL)
    finally:
        s.close()


def scenario_kill_holders():
    s = Sim()
    try:
        pid = holder_proc()
        s.set(holders=[pid])
        time.sleep(0.2)
        r = s.run("gpu-to-vm", "--kill")
        check(r.returncode == 0, f"to-vm --kill failed: {r.stderr}")
        check(s.driver() == "vfio-pci", f"driver {s.driver()}")
    finally:
        s.close()


def scenario_stuck_ref_rolls_back():
    s = Sim(stuck_ref=True)
    try:
        r = s.run("gpu-to-vm")
        check(r.returncode != 0, "to-vm should fail when nvidia won't unload")
        check("Could not unload nvidia" in r.stderr, f"rollback ended without its error message: {r.stderr}")
        check(s.driver() == "nvidia", f"driver {s.driver()}")
        check(all(m in s.state["loaded"] for m in MODULES), f"rollback incomplete: {s.state['loaded']}")
        check(s.state["services"]["nvidia-persistenced.service"], "persistenced not restored")
    finally:
        s.close()


def scenario_vm_running_refuses():
    s = Sim()
    try:
        check(s.run("gpu-to-vm").returncode == 0, "setup")
        s.set(vm_running=True)
        r = s.run("gpu-to-host")
        check(r.returncode != 0, "to-host should refuse while the VM runs")
        check(s.driver() == "vfio-pci", "driver changed under the VM")
    finally:
        s.close()


def scenario_no_d3cold_uses_reset():
    s = Sim(d3cold_ok=False)
    try:
        check(s.run("gpu-to-vm").returncode == 0, "setup")
        r = s.run("gpu-to-host")
        check(r.returncode == 0, f"to-host failed: {r.stderr}")
        check("pci-reset" in s.state["calls"], "no PCI reset fallback")
        check(s.driver() == "nvidia", f"driver {s.driver()}")
    finally:
        s.close()


def scenario_bad_init_recovers():
    s = Sim()
    try:
        check(s.run("gpu-to-vm").returncode == 0, "setup")
        s.set(bad_inits=1)
        r = s.run("gpu-to-host")
        check(r.returncode == 0, f"to-host failed: {r.stderr}")
        check("pci-remove" in s.state["calls"] and "pci-rescan" in s.state["calls"], "no remove/rescan")
        check(s.driver() == "nvidia" and s.state["healthy"], "GPU not healthy after recovery")
    finally:
        s.close()


def scenario_dead_gpu_reports():
    s = Sim()
    try:
        check(s.run("gpu-to-vm").returncode == 0, "setup")
        s.set(bad_inits=5)
        r = s.run("gpu-to-host")
        check(r.returncode != 0, "to-host should report failure")
        check("reboot" in r.stderr, f"no reboot advice: {r.stderr}")
    finally:
        s.close()


def scenario_hook():
    s = Sim()
    try:
        r = s.run("libvirt-hook", "otherVM", "prepare", "begin")
        check(r.returncode == 0 and s.driver() == "nvidia", "hook touched the GPU for another VM")
        r = s.run("libvirt-hook", "win11", "prepare", "begin")
        check(r.returncode == 0 and s.driver() == "vfio-pci", f"prepare hook: {r.stderr}")
        check(any(c.startswith("systemd-run") and "systemd-inhibit" in c for c in s.state["calls"]), "no sleep inhibitor")
        r = s.run("libvirt-hook", "win11", "release", "end")
        check(r.returncode == 0, "release hook failed")
        check(any(c.startswith("systemd-run") and "gpu-to-host" in c for c in s.state["calls"]), "gpu-to-host not scheduled")
        pid = holder_proc()
        s.run("gpu-to-host")
        s.set(holders=[pid]); time.sleep(0.2)
        r = s.run("libvirt-hook", "win11", "prepare", "begin")
        check(r.returncode != 0, "prepare hook must fail (abort VM start) when the GPU is held")
        os.kill(pid, signal.SIGKILL)
    finally:
        s.close()


def scenario_restart_during_return():
    """VM started again while the previous release's gpu-to-host still waits for D3cold."""
    s = Sim(d3cold_ok=False)
    try:
        check(s.run("gpu-to-vm").returncode == 0, "setup")
        bg = {}
        t = threading.Thread(target=lambda: bg.setdefault("r", s.run("gpu-to-host")))
        t.start(); time.sleep(0.5)
        r = s.run("libvirt-hook", "win11", "prepare", "begin")   # waits for the lock
        check(r.returncode == 0, f"restart failed: {r.stderr}")
        s.load(); n = len(s.state["calls"])
        s.set(vm_running=True)                                     # QEMU has the GPU now
        t.join()
        s.load()
        late = s.state["calls"][n:]
        check(s.driver() == "vfio-pci", f"GPU taken from the running VM (driver {s.driver()})")
        check("pci-reset" not in late, "GPU reset while the VM had it")
    finally:
        s.close()


def scenario_rollback_keeps_holder_detection():
    """After a refused switch, a second attempt still names the app holding the GPU."""
    s = Sim(stuck_ref=True)
    try:
        check(s.run("gpu-to-vm").returncode != 0, "first attempt should fail")
        s.set(stuck_ref=False)
        pid = holder_proc(); s.set(holders=[pid]); time.sleep(0.2)
        r = s.run("gpu-to-vm")
        check(r.returncode != 0 and "sleep" in r.stderr, f"holder not named after rollback: {r.stderr}")
        os.kill(pid, signal.SIGKILL)
    finally:
        s.close()


def scenario_compositor_buffer():
    """An nv app closed but the compositor kept its frame: nvidia_drm pinned with no fd holder."""
    s = Sim(buffer_ref=True)
    try:
        time.sleep(0.2)
        r = s.run("gpu-holders")
        check(r.returncode == 2 and "Log out" in r.stdout, f"gpu-holders missed the hidden reference: rc={r.returncode} {r.stdout}")
        for args in [(), ("--kill",)]:
            r = s.run("gpu-to-vm", *args)
            check(r.returncode != 0 and "Log out" in r.stderr, f"to-vm {args} should refuse with advice: {r.stderr}")
            check(not any(c.startswith("modprobe -r") for c in s.state["calls"]), "tried to unload anyway")
            check(s.driver() == "nvidia" and all(m in s.state["loaded"] for m in MODULES), "state changed")
        s.set(buffer_ref=False); time.sleep(0.2)               # logged out and back in
        r = s.run("gpu-to-vm")
        check(r.returncode == 0 and s.driver() == "vfio-pci", f"to-vm after release: {r.stderr}")
    finally:
        s.close()


def scenario_kill_then_compositor_buffer():
    """--kill closes the app, but its last frame stays with the compositor."""
    s = Sim()
    try:
        pid = holder_proc()
        s.set(holders=[pid], buffer_ref=True); time.sleep(0.2)
        r = s.run("gpu-to-vm", "--kill")
        check(r.returncode != 0 and "Log out" in r.stderr, f"--kill should end with logout advice: {r.stderr}")
        check(s.driver() == "nvidia", f"driver {s.driver()}")
    finally:
        s.close()


def scenario_hook_windows_disk():
    """existingWindows: the disk is assembled before the GPU switch, and undone if that refuses."""
    s = Sim()
    try:
        with open(s.root / "gpu-handoff.conf", "a") as f:
            f.write("WINDOWS_DISK=/dev/fake\nWINDOWS_PARTITIONS='1 2'\n")
        wd, log, bad = s.bin / "windows-disk", s.root / "disk.log", s.root / "disk.bad"
        wd.write_text(f'#!/bin/sh\necho "$1" >> {log}\n[ "$1" != up ] || [ ! -e {bad} ]\n'); wd.chmod(0o755)
        r = s.run("libvirt-hook", "win11", "prepare", "begin")
        check(r.returncode == 0 and s.driver() == "vfio-pci" and log.read_text() == "up\n", f"prepare: {r.stderr}")
        r = s.run("libvirt-hook", "win11", "release", "end")
        check(r.returncode == 0 and log.read_text() == "up\ndown\n", "release didn't take the disk down")
        s.run("gpu-to-host")
        pid = holder_proc(); s.set(holders=[pid]); time.sleep(0.2); log.write_text("")
        r = s.run("libvirt-hook", "win11", "prepare", "begin")
        check(r.returncode != 0 and log.read_text() == "up\ndown\n", "disk left assembled after a refused switch")
        os.kill(pid, signal.SIGKILL); s.set(holders=[]); time.sleep(0.2)
        bad.touch()
        r = s.run("libvirt-hook", "win11", "prepare", "begin")
        check(r.returncode != 0 and s.driver() == "nvidia", "GPU switched although the disk refused")
    finally:
        s.close()


def scenario_xwayland_frame_is_released():
    """An X11 nv app closed and idle Xwayland kept its last frame: nudged, then handed over, no logout."""
    s = Sim(x11_ref=True)
    try:
        time.sleep(0.2)
        r = s.run("gpu-to-vm")
        check(r.returncode == 0 and s.driver() == "vfio-pci", f"to-vm: {r.stdout}{r.stderr}")
        check(any(c.startswith("release-x11-frames") for c in s.state["calls"]), "Xwayland wasn't nudged")
    finally:
        s.close()


SCENARIOS = [scenario_happy, scenario_holder_refuses, scenario_kill_holders, scenario_stuck_ref_rolls_back,
             scenario_vm_running_refuses, scenario_no_d3cold_uses_reset, scenario_bad_init_recovers,
             scenario_dead_gpu_reports, scenario_hook, scenario_restart_during_return,
             scenario_rollback_keeps_holder_detection, scenario_compositor_buffer,
             scenario_kill_then_compositor_buffer,
             scenario_hook_windows_disk, scenario_xwayland_frame_is_released]

if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--stub":
        sys.exit(stub(sys.argv[2], sys.argv[3], sys.argv[4:]))
    failed = 0
    for sc in SCENARIOS:
        try:
            sc()
            print(f"PASS {sc.__name__}")
        except Exception as e:
            failed += 1
            print(f"FAIL {sc.__name__}: {e}")
    sys.exit(1 if failed else 0)
