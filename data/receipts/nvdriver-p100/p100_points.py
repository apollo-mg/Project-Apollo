#!/usr/bin/env python3
"""Clock, voltage, power-counter and memory registers of each P100 at idle and at six load points, for h4rm0n1c's vbios-lab (list of 2026-12-31).
Run as root on NVIDIA's driver, nothing else on the cards:   sudo python3 -I p100_points.py MODEL.gguf LLAMA_BENCH OUTDIR
Registers are only READ (the card's BAR0 is mapped read-only). The one thing changed is the application clock, through nvidia-smi; each card's own
setting is written down first and put back at the end, also after an error or Ctrl-C (not with -rac: that gives the factory default, not our setting).
0x0202f4 and 0x0202f8 are never read: they can reveal a value unique to the chip. No serial numbers are queried."""
import json, mmap, os, pwd, signal, subprocess, sys, time
VOLT = [0x020340, 0x020344, 0x020348, 0x02034c, 0x00e118, 0x00e11c, 0x00e120]
CLK = [0x132a58, 0x136258, 0x136458, 0x136e58]
PWR = [0x020050, 0x020154, 0x020158, 0x0202e8, 0x0202ec, 0x020330, 0x020334]
MEM = [0x132128, 0x13212c]
IDLE_ONCE = [0x10e5c0]
REGS = VOLT + CLK + PWR + MEM
assert not {0x0202f4, 0x0202f8} & set(REGS + IDLE_ONCE)
POINTS = [("1063 cool", 1063), ("544", 544), ("810", 810), ("1189", 1189), ("1328", 1328), ("1063 warm", 1063)]
BOOT0, SYS = 0x130000a1, os.environ.get("P100_TEST_SYS", "/sys/bus/pci/devices")
TEST = "P100_TEST_SYS" in os.environ; SETTLE, N = (0.2, 2) if TEST else (25, 5)
Q = ["pci.bus_id", "vbios_version", "driver_version", "clocks.gr", "clocks.mem", "clocks.applications.gr", "clocks.applications.mem", "pstate", "temperature.gpu", "power.draw", "power.limit", "clocks_throttle_reasons.active"]

def run(*a): return subprocess.run(a, capture_output=True, text=True, check=True).stdout
def smi():
    out = {}
    for l in run("nvidia-smi", "--query-gpu=" + ",".join(Q), "--format=csv,noheader,nounits").strip().splitlines():
        d = dict(zip(Q, [x.strip() for x in l.split(",")])); out[d.pop("pci.bus_id").lower()[4:]] = d
    return out
def regs(bdf, offs):
    fd = os.open(f"{SYS}/{bdf}/resource0", os.O_RDONLY | os.O_SYNC)
    try:
        m = mmap.mmap(fd, 0x1000000, mmap.MAP_SHARED, mmap.PROT_READ); w = memoryview(m).cast("I")
        try: return {f"0x{o:06x}": f"{int(w[o // 4]):08x}" for o in offs}
        finally: w.release(); m.close()
    finally: os.close(fd)
def kernel(): return [l for l in run("journalctl", "-k", "-b", "--no-pager", "-o", "short-monotonic").splitlines() if "NVRM" in l or "Xid" in l]
def stop(why): raise SystemExit(f"STOPPED: {why}")

def main(model, bench, outdir):
    TEST or os.geteuid() == 0 or stop("needs sudo")
    user = pwd.getpwnam(os.environ.get("SUDO_USER") or pwd.getpwuid(os.getuid()).pw_name)
    os.path.isfile(model) and os.path.isfile(bench) or stop("model or llama-bench not found")
    run("nvidia-smi", "--query-compute-apps=pid", "--format=csv,noheader").strip() and stop("something is running on the cards")
    os.makedirs(outdir, exist_ok=True); path = f"{outdir}/p100-points.json"; os.path.exists(path) and stop(f"{path} exists already")
    first = smi(); cards = sorted(first); k0 = kernel()
    for c in cards: regs(c, [0])["0x000000"] == f"{BOOT0:08x}" or stop(f"{c} is not a P100 of the kind this was written for")
    out = {"taken": time.strftime("%F %T %z"), "before": first, "points": []}; loads = []
    def save():
        with open(path + ".part", "w") as f: json.dump(out, f, indent=1); f.flush(); os.fsync(f.fileno())
        os.replace(path + ".part", path); TEST or os.chown(path, user.pw_uid, user.pw_gid)
    def sample(name, want, offs=REGS, n=None):
        for i in range(n or N):
            a = smi(); r = {c: regs(c, offs) for c in cards}; b = smi()
            out["points"].append({"point": name, "asked_mhz": want, "sample": i, "t": round(time.time(), 2), "cards": {c: {"before": a[c], "regs": r[c], "after": b[c]} for c in cards}}); time.sleep(0.1 if TEST else 1)
        save(); new = kernel()[len(k0):]
        if new: out["kernel"] = new; save(); stop("the kernel log has new lines from the driver: " + new[0][:200])
        print(time.strftime("%T"), f"{name:10s}", " | ".join(f"{c[5:]}: {b[c]['clocks.gr']} MHz {b[c]['pstate']} {b[c]['temperature.gpu']} C {b[c]['power.draw']} W" for c in cards), flush=True)
    def clocks(c, mem, gr): run("nvidia-smi", "-i", c, "-ac", f"{mem},{gr}")
    try:
        sample("idle", None); sample("idle once", None, IDLE_ONCE, 1)
        for i, c in enumerate(cards):
            clocks(c, 715, POINTS[0][1])
            cmd = [bench, "-m", model, "-ngl", "99", "-sm", "none", "-mg", "0", "-p", "0", "-n", "512", "-r", "400"]; log = open(f"{outdir}/load_{i}.txt", "w")
            env = {"PATH": "/usr/bin:/bin", "HOME": user.pw_dir, "CUDA_DEVICE_ORDER": "PCI_BUS_ID", "CUDA_VISIBLE_DEVICES": str(i)}
            loads.append(subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env, start_new_session=True, **({} if TEST else {"user": user.pw_uid, "group": user.pw_gid, "extra_groups": []})))
        for _ in range(1 if TEST else 90):
            time.sleep(0.2 if TEST else 2); u = [float(x) for x in run("nvidia-smi", "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits").split()]
            if min(u) > 50: break
        else: stop("the load did not start; see load_0.txt")
        for name, mhz in POINTS:
            for c in cards: clocks(c, 715, mhz)
            time.sleep(SETTLE); any(p.poll() is not None for p in loads) and stop("the load ended early; see load_0.txt"); sample(name, mhz)
        out["complete"] = True
    finally:
        for s in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP): signal.signal(s, signal.SIG_IGN)
        for p in loads: p.poll() is None and p.terminate()
        for p in loads:
            try: p.wait(20)
            except subprocess.TimeoutExpired: p.kill(); p.wait()
        for c in cards:
            try: clocks(c, first[c]["clocks.applications.mem"], first[c]["clocks.applications.gr"])
            except subprocess.CalledProcessError as e: print("COULD NOT PUT BACK", c, (e.stdout or "") + (e.stderr or ""))
        last = smi(); out["after"] = last; save()
        for c in cards: print(c, "clock setting before", first[c]["clocks.applications.gr"], "now", last[c]["clocks.applications.gr"], "OK" if last[c]["clocks.applications.gr"] == first[c]["clocks.applications.gr"] else "NOT PUT BACK")
    print("POINTS_DONE. Tell Claude.")

if __name__ == "__main__":
    for s in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP): signal.signal(s, lambda *_: sys.exit("stopped by a signal"))
    len(sys.argv) == 4 or stop("usage: sudo python3 -I p100_points.py MODEL.gguf LLAMA_BENCH OUTDIR")
    main(*sys.argv[1:])
