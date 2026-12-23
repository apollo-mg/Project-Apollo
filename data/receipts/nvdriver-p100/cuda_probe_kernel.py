"""One CUDA program for PREREG_580ACR.md: context, a 64 MiB round trip, and one small kernel whose every result is checked. ctypes on libcuda only.
Each step is printed BEFORE it runs. It ends by itself; do not run it under `timeout` and do not kill it (dcr000's request). Usage: cuda_probe_kernel.py [device]"""
import array, ctypes as C, os, sys, time
t0 = time.time(); say = lambda s: print(f"[{time.time() - t0:7.2f}s] {s}", flush=True); cu = C.CDLL("libcuda.so.1")
PTX = b""".version 6.0
.target sm_60
.address_size 64
.visible .entry affine(.param .u64 p, .param .u32 n) {
  .reg .pred %q; .reg .b32 %r<8>; .reg .b64 %d<5>;
  ld.param.u64 %d1,[p]; ld.param.u32 %r1,[n];
  mov.u32 %r2,%tid.x; mov.u32 %r3,%ctaid.x; mov.u32 %r4,%ntid.x; mad.lo.u32 %r5,%r3,%r4,%r2;
  setp.ge.u32 %q,%r5,%r1; @%q bra done;
  mul.wide.u32 %d2,%r5,4; cvta.to.global.u64 %d3,%d1; add.s64 %d4,%d3,%d2;
  ld.global.u32 %r6,[%d4]; mad.lo.u32 %r7,%r6,3,%r5; st.global.u32 [%d4],%r7;
done: ret; }
\0"""
def do(name, *a):
    say(f"{name} ..."); r = getattr(cu, name)(*a); say(f"{name} = {r}")
    if r: print("PROBE_FAILED", name, r, flush=True); sys.exit(1)
do("cuInit", 0); n = C.c_int(); do("cuDeviceGetCount", C.byref(n)); say(f"devices {n.value}"); d = C.c_int(); do("cuDeviceGet", C.byref(d), int(sys.argv[1]) if len(sys.argv) > 1 else 0)
b = C.create_string_buffer(64); cu.cuDeviceGetPCIBusId(b, 64, d); nm = C.create_string_buffer(128); cu.cuDeviceGetName(nm, 128, d); say(f"{nm.value.decode()} at {b.value.decode()}")
ctx = C.c_void_p(); do("cuDevicePrimaryCtxRetain", C.byref(ctx), d); do("cuCtxSetCurrent", ctx)
S = 64 << 20; p = C.c_uint64(); do("cuMemAlloc_v2", C.byref(p), C.c_size_t(S)); raw = os.urandom(S); out = C.create_string_buffer(S)
do("cuMemcpyHtoD_v2", p, raw, C.c_size_t(S)); do("cuMemcpyDtoH_v2", out, p, C.c_size_t(S)); trip = out.raw == raw; say(f"64 MiB round trip identical: {trip}")
N = 1 << 20; m = C.c_void_p(); do("cuModuleLoadData", C.byref(m), PTX); f = C.c_void_p(); do("cuModuleGetFunction", C.byref(f), m, b"affine")
a1, a2 = C.c_uint64(p.value), C.c_uint32(N); args = (C.c_void_p * 2)(C.cast(C.byref(a1), C.c_void_p), C.cast(C.byref(a2), C.c_void_p))
do("cuLaunchKernel", f, N // 256, 1, 1, 256, 1, 1, 0, None, args, None); do("cuCtxSynchronize"); do("cuMemcpyDtoH_v2", out, p, C.c_size_t(4 * N))
x, y = array.array("I", raw[:4 * N]), array.array("I", out.raw[:4 * N]); bad = sum(v != (u * 3 + i) & 0xffffffff for i, (u, v) in enumerate(zip(x, y))); say(f"kernel results wrong: {bad} of {N}")
do("cuModuleUnload", m); do("cuMemFree_v2", p); do("cuDevicePrimaryCtxRelease_v2", d); ok = trip and not bad; print("PROBE_OK" if ok else "PROBE_MISMATCH", flush=True); sys.exit(0 if ok else 4)
