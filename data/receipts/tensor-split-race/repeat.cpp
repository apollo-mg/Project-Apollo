// No LoRA at all: how often does the same tiny prompt give other logits, layer split and tensor split, fresh context each time?
#include "llama.h"
#include "llama-cpp.h"
#include "ggml-backend.h"
#include <array>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <vector>
static std::vector<float> run(llama_model * m) {
    llama_context_params p = llama_context_default_params(); p.n_ctx = 64; p.n_batch = 16; p.n_ubatch = 16; llama_context_ptr ctx(llama_init_from_model(m, p));
    std::array<llama_token, 8> t = {1, 2, 3, 4, 5, 6, 7, 8}; if (llama_decode(ctx.get(), llama_batch_get_one(t.data(), t.size())) != 0) return {};
    const float * l = llama_get_logits_ith(ctx.get(), -1); return std::vector<float>(l, l + llama_vocab_n_tokens(llama_model_get_vocab(m)));
}
static double rel(const std::vector<float> & a, const std::vector<float> & b) { double d = 0, n = 0; for (size_t i = 0; i < a.size(); ++i) { d += (a[i]-b[i])*(a[i]-b[i]); n += a[i]*a[i]; } return std::sqrt(d/(n + 1e-30)); }
int main(int argc, char ** argv) { // MODEL N
    llama_log_set([](ggml_log_level l, const char * t, void *) { if (l >= GGML_LOG_LEVEL_ERROR) fputs(t, stderr); }, nullptr); llama_backend_init(); const int N = atoi(argv[2]);
    std::vector<ggml_backend_dev_t> devs; for (size_t i = 0; i < ggml_backend_dev_count(); ++i) if (ggml_backend_dev_type(ggml_backend_dev_get(i)) == GGML_BACKEND_DEVICE_TYPE_GPU) devs.push_back(ggml_backend_dev_get(i)); devs.push_back(nullptr);
    auto load = [&](llama_split_mode s) { llama_model_params p = llama_model_default_params(); p.n_gpu_layers = 99; p.split_mode = s; p.devices = devs.data(); return llama_model_ptr(llama_model_load_from_file(argv[1], p)); };
    auto ml = load(LLAMA_SPLIT_MODE_LAYER), mt = load(LLAMA_SPLIT_MODE_TENSOR); const auto ref = run(ml.get()); int bl = 0, bt = 0; std::map<int, int> h; double worst = 0;
    for (int i = 0; i < N; ++i) { const double a = rel(ref, run(ml.get())), b = rel(ref, run(mt.get())); bl += a > 1e-5; bt += b > 1e-5; worst = std::max(worst, b); if (b > 1e-5) h[int(std::floor(std::log10(b)))]++; }
    printf("runs %d | layer split off by more than 1e-5: %d | tensor split: %d, worst %.2e |", N, bl, bt, worst); for (auto & [k, v] : h) printf(" 1e%d:%d", k, v); puts("");
}
