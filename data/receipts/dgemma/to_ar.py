#!/usr/bin/env python3
"""to_ar.py IN OUT [--writing-scale]: DiffusionGemma GGUF -> the same weights as an ordinary gemma4 GGUF. Settings renamed, self-conditioning tensors left out, layer_output_scale taken from enc_layer_output_scale (the scale the model uses when it reads); --writing-scale keeps the decoder's own scale (gate G2's control). Every other tensor is copied byte for byte."""
import sys
sys.path.insert(0, __import__("os").path.expanduser("~/dgemma/gguf-py"))
import gguf
src, dst = sys.argv[1:3]; keep = "--writing-scale" in sys.argv; r = gguf.GGUFReader(src); w = gguf.GGUFWriter(dst, "gemma4", endianess=r.endianess)
for k, f in r.fields.items():
    if k.startswith("GGUF.") or k in ("general.architecture", "diffusion.canvas_length", "diffusion-gemma.attention.causal"): continue
    t = f.types[0]; w.add_key_value(k.replace("diffusion-gemma.", "gemma4.", 1), f.contents(), t, f.types[-1] if t == gguf.GGUFValueType.ARRAY else None)
T = {t.name: t for t in r.tensors}; n = {"copied": 0, "scale": 0, "left out": 0}; order = []
for name, t in T.items():
    if name.startswith("self_cond_") or name.endswith("enc_layer_output_scale.weight"): n["left out"] += 1; continue
    s = t
    if name.endswith(".layer_output_scale.weight") and not keep: s = T[name.replace("layer_output_scale", "enc_layer_output_scale")]; n["scale"] += 1
    else: n["copied"] += 1
    order.append((name, s)); w.add_tensor_info(name, s.data.shape, s.data.dtype, s.data.nbytes, s.tensor_type)
w.write_header_to_file(); w.write_kv_data_to_file(); w.write_ti_data_to_file()
for _, s in order: w.write_tensor_data(s.data)
w.close(); print("AR_FILE_OK", n, "differs between scales:", sum(float(T[x].data[0]) != float(T[x.replace("layer_output_scale", "enc_layer_output_scale")].data[0]) for x in T if x.endswith(".layer_output_scale.weight") and "enc_" not in x))
