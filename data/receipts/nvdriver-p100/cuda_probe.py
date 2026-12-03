"""CUDA driver-API probe (ctypes on libcuda.so.1). Each step is logged BEFORE it runs, so a hang shows where it stopped.
Usage: python3 cuda_probe.py [device_index]   (run under `timeout 120`). 2026-12-02 nvdriver retest (R3, R4)."""
import ctypes, os, sys, time

dev_index = int(sys.argv[1]) if len(sys.argv) > 1 else 0
t0 = time.time()


def step(name):
    print(f"[{time.time() - t0:7.2f}s] {name} ...", flush=True)


def rc(name, r):
    print(f"[{time.time() - t0:7.2f}s] {name} = {r}", flush=True)
    return r


cu = ctypes.CDLL("libcuda.so.1")
step("cuInit")
if rc("cuInit", cu.cuInit(0)) != 0:
    sys.exit(1)
ver = ctypes.c_int()
cu.cuDriverGetVersion(ctypes.byref(ver))
print(f"driver API version {ver.value}", flush=True)
n = ctypes.c_int()
step("cuDeviceGetCount")
if rc("cuDeviceGetCount", cu.cuDeviceGetCount(ctypes.byref(n))) != 0:
    sys.exit(1)
print(f"device count {n.value}", flush=True)
for i in range(n.value):
    d = ctypes.c_int()
    r = cu.cuDeviceGet(ctypes.byref(d), i)
    name = ctypes.create_string_buffer(128)
    cu.cuDeviceGetName(name, 128, d)
    mem = ctypes.c_size_t()
    cu.cuDeviceTotalMem_v2(ctypes.byref(mem), d)
    maj, mi = ctypes.c_int(), ctypes.c_int()
    cu.cuDeviceGetAttribute(ctypes.byref(maj), 75, d)  # COMPUTE_CAPABILITY_MAJOR
    cu.cuDeviceGetAttribute(ctypes.byref(mi), 76, d)   # COMPUTE_CAPABILITY_MINOR
    print(f"device {i}: cuDeviceGet={r} name={name.value.decode()} totalMem={mem.value / 2**30:.2f} GiB cc={maj.value}.{mi.value}", flush=True)
if dev_index >= n.value:
    sys.exit(1)
d = ctypes.c_int()
cu.cuDeviceGet(ctypes.byref(d), dev_index)
ctx = ctypes.c_void_p()
step(f"cuDevicePrimaryCtxRetain(dev {dev_index})")
if rc("cuDevicePrimaryCtxRetain", cu.cuDevicePrimaryCtxRetain(ctypes.byref(ctx), d)) != 0:
    sys.exit(2)
step("cuCtxSetCurrent")
if rc("cuCtxSetCurrent", cu.cuCtxSetCurrent(ctx)) != 0:
    sys.exit(2)
size = 64 * 2**20
dptr = ctypes.c_uint64()
step("cuMemAlloc_v2 64 MiB")
if rc("cuMemAlloc_v2", cu.cuMemAlloc_v2(ctypes.byref(dptr), ctypes.c_size_t(size))) != 0:
    sys.exit(3)
src = os.urandom(size)
hsrc = ctypes.create_string_buffer(src, size)
hdst = ctypes.create_string_buffer(size)
step("cuMemcpyHtoD_v2")
if rc("cuMemcpyHtoD_v2", cu.cuMemcpyHtoD_v2(dptr, hsrc, ctypes.c_size_t(size))) != 0:
    sys.exit(3)
step("cuMemcpyDtoH_v2")
if rc("cuMemcpyDtoH_v2", cu.cuMemcpyDtoH_v2(hdst, dptr, ctypes.c_size_t(size))) != 0:
    sys.exit(3)
same = hdst.raw == src
print(f"round trip 64 MiB byte-identical: {same}", flush=True)
step("cuMemsetD8_v2 0x5a + readback")
rc("cuMemsetD8_v2", cu.cuMemsetD8_v2(dptr, ctypes.c_ubyte(0x5A), ctypes.c_size_t(size)))
rc("cuCtxSynchronize", cu.cuCtxSynchronize())
cu.cuMemcpyDtoH_v2(hdst, dptr, ctypes.c_size_t(size))
print(f"memset readback all 0x5a: {hdst.raw == bytes([0x5A]) * size}", flush=True)
cu.cuMemFree_v2(dptr)
cu.cuDevicePrimaryCtxRelease(d)
print("PROBE_DONE", "OK" if same else "MISMATCH", flush=True)
sys.exit(0 if same else 4)
