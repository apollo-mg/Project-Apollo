// For each 2D/3D weight of a tiny model: attach a random LoRA to that one weight, compare last-token logits of layer split and tensor split.
#include "llama.h"
#include "llama-cpp.h"
#include "llama-arch.h"
#include "llama-model.h"
#include "ggml-backend.h"
#include "gguf.h"
#include <array>
#include <cmath>
#include <cstdio>
#include <map>
#include <string>
#include <vector>
static void write_adapter(const char * path, const llama_model * m, const std::string & name) {
    const ggml_tensor * w = m->get_tensor(name.c_str()); const int64_t r = 4; uint32_t seed = 12345;
    gguf_context_ptr g(gguf_init_empty()); gguf_set_val_str(g.get(), "general.type", "adapter"); gguf_set_val_str(g.get(), "general.architecture", llm_arch_name(m->arch));
    gguf_set_val_str(g.get(), "adapter.type", "lora"); gguf_set_val_f32(g.get(), "adapter.lora.alpha", 4.0f);
    ggml_context_ptr c(ggml_init({size_t((w->ne[0]+w->ne[1])*r*w->ne[2])*4 + 2*ggml_tensor_overhead() + 4096, nullptr, false}));
    ggml_tensor * a = w->ne[2] > 1 ? ggml_new_tensor_3d(c.get(), GGML_TYPE_F32, w->ne[0], r, w->ne[2]) : ggml_new_tensor_2d(c.get(), GGML_TYPE_F32, w->ne[0], r);
    ggml_tensor * b = w->ne[2] > 1 ? ggml_new_tensor_3d(c.get(), GGML_TYPE_F32, r, w->ne[1], w->ne[2]) : ggml_new_tensor_2d(c.get(), GGML_TYPE_F32, r, w->ne[1]);
    ggml_set_name(a, (name + ".lora_a").c_str()); ggml_set_name(b, (name + ".lora_b").c_str());
    for (ggml_tensor * t : {a, b}) for (int64_t i = 0; i < ggml_nelements(t); ++i) { seed = 1664525u*seed + 1013904223u; ((float *) t->data)[i] = (float(int32_t(seed >> 8) % 2001) - 1000.0f)*3e-4f; }
    gguf_add_tensor(g.get(), a); gguf_add_tensor(g.get(), b); gguf_write_to_file(g.get(), path, false);
}
static std::vector<float> run(llama_model * m, const char * lora) {
    llama_context_params p = llama_context_default_params(); p.n_ctx = 64; p.n_batch = 16; p.n_ubatch = 16;
    llama_adapter_lora * ad = lora ? llama_adapter_lora_init(m, lora) : nullptr; if (lora && !ad) return {};
    llama_context_ptr ctx(llama_init_from_model(m, p)); if (!ctx) return {};
    float s = 1.0f; if (ad) GGML_ASSERT(llama_set_adapters_lora(ctx.get(), &ad, 1, &s) == 0);
    std::array<llama_token, 8> t = {1, 2, 3, 4, 5, 6, 7, 8}; if (llama_decode(ctx.get(), llama_batch_get_one(t.data(), t.size())) != 0) return {};
    const float * l = llama_get_logits_ith(ctx.get(), -1); std::vector<float> v(l, l + llama_vocab_n_tokens(llama_model_get_vocab(m)));
    ctx.reset(); if (ad) llama_adapter_lora_free(ad); return v;
}
static double rel(const std::vector<float> & a, const std::vector<float> & b) { double d = 0, n = 0; for (size_t i = 0; i < a.size(); ++i) { d += (a[i]-b[i])*(a[i]-b[i]); n += a[i]*a[i]; } return std::sqrt(d/(n + 1e-30)); }
int main(int argc, char ** argv) { // MODEL TMPDIR [only this weight]
    llama_log_set([](ggml_log_level l, const char * t, void *) { if (l >= GGML_LOG_LEVEL_ERROR) fputs(t, stderr); }, nullptr); llama_backend_init();
    std::vector<ggml_backend_dev_t> devs; for (size_t i = 0; i < ggml_backend_dev_count(); ++i) if (ggml_backend_dev_type(ggml_backend_dev_get(i)) == GGML_BACKEND_DEVICE_TYPE_GPU) devs.push_back(ggml_backend_dev_get(i)); devs.push_back(nullptr);
    auto load = [&](llama_split_mode s) { llama_model_params p = llama_model_default_params(); p.n_gpu_layers = 99; p.split_mode = s; p.devices = devs.data(); return llama_model_ptr(llama_model_load_from_file(argv[1], p)); };
    auto ml = load(LLAMA_SPLIT_MODE_LAYER), mt = load(LLAMA_SPLIT_MODE_TENSOR); GGML_ASSERT(ml && mt);
    const auto l0 = run(ml.get(), nullptr), t0 = run(mt.get(), nullptr); printf("model %s devices %zu | no LoRA: tensor vs layer %.2e\n", llm_arch_name(ml->arch), devs.size() - 1, rel(l0, t0)); fflush(stdout);
    llama_meta_device_get_split_state_userdata ud{devs.size() - 1, mt.get()}; std::map<std::string, std::array<int, 3>> sum;
    for (const auto & [name, t] : ml->tensors_by_name) {
        if (argc > 3 && name != argv[3]) continue;
        if (name.find("weight") == std::string::npos || t->ne[1] < 2 || t->ne[3] > 1 || name.find("norm") != std::string::npos || name.find("token_embd") != std::string::npos) continue;
        const std::string f = std::string(argv[2]) + "/one.gguf"; write_adapter(f.c_str(), ml.get(), name);
        const auto ss = llama_meta_device_get_split_state(mt->get_tensor(name.c_str()), &ud); long long sh[2] = {0, 0};
        if (ss.axis < GGML_MAX_DIMS) for (uint32_t k = 0; k < ss.n_segments; ++k) for (int d = 0; d < 2; ++d) sh[d] += (long long) ss.ne[k*2 + d]*ss.nr[k];
        printf("%-34s axis %2d %-10s ", name.c_str(), int(ss.axis), ss.axis >= GGML_MAX_DIMS ? "whole" : (sh[0] && sh[1]) ? "SPLIT" : "one-card"); fflush(stdout);
        const auto a = run(ml.get(), f.c_str()); if (a.empty()) { puts("layer split refuses it"); continue; }
        const auto b = run(mt.get(), f.c_str()); if (b.empty()) { puts("TENSOR REFUSES IT"); continue; }
        printf("LoRA moves the output by %.2e, tensor vs layer %.2e %s\n", rel(l0, a), rel(a, b), rel(l0, a) == 0 ? "(not used here)" : rel(a, b) < 1e-3 ? "ok" : "DIFFERENT"); fflush(stdout);
    }
    puts("END");
}
