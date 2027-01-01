// Average of what the n-gram table adds ("ple_contrib") while the model reads ordinary text. usage: meanpush MODEL TEXT OUT.f32 WINDOWS
#include "llama.h"
#include "ggml-backend.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <sstream>
#include <vector>
struct acc { std::vector<double> sum; double norm = 0; long n = 0; std::vector<float> buf; };
static bool cb(ggml_tensor * t, bool ask, void * ud) {
    const bool hit = strncmp(t->name, "ple_contrib", 11) == 0;
    if (ask) { return hit; }
    if (!hit) { return true; }
    acc & a = *(acc *) ud; const size_t d = t->ne[0]*t->ne[1], n = t->ne[2]*t->ne[3];
    if (t->type != GGML_TYPE_F32) { fprintf(stderr, "unexpected type\n"); exit(2); }
    a.buf.resize(d*n); ggml_backend_tensor_get(t, a.buf.data(), 0, d*n*sizeof(float)); a.sum.resize(d);
    for (size_t i = 0; i < n; ++i) { double q = 0; for (size_t j = 0; j < d; ++j) { const double x = a.buf[i*d+j]; a.sum[j] += x; q += x*x; } a.norm += std::sqrt(q); a.n++; }
    return true;
}
int main(int c, char ** v) {
    if (c < 5) { return 1; }
    llama_backend_init(); auto mp = llama_model_default_params(); mp.n_gpu_layers = 99;
    llama_model * m = llama_model_load_from_file(v[1], mp); if (!m) { return 1; }
    acc a; auto cp = llama_context_default_params(); cp.n_ctx = 2048; cp.n_batch = 512; cp.n_ubatch = 512; cp.cb_eval = cb; cp.cb_eval_user_data = &a;
    llama_context * ctx = llama_init_from_model(m, cp); if (!ctx) { return 1; }
    std::ifstream f(v[2]); std::stringstream ss; ss << f.rdbuf(); const std::string s = ss.str();
    std::vector<llama_token> tk(s.size()+8); int n = llama_tokenize(llama_model_get_vocab(m), s.data(), s.size(), tk.data(), tk.size(), false, false); if (n <= 0) { return 1; }
    for (int w = 0; w < atoi(v[4]) && (w+1)*2048 <= n; ++w) {
        llama_memory_clear(llama_get_memory(ctx), true);
        for (int k = 0; k < 2048; k += 512) { if (llama_decode(ctx, llama_batch_get_one(tk.data() + w*2048 + k, 512))) { fprintf(stderr, "decode failed\n"); return 1; } }
    }
    std::vector<float> o(a.sum.size()); double q = 0; for (size_t j = 0; j < o.size(); ++j) { o[j] = a.sum[j]/a.n; q += (double) o[j]*o[j]; }
    FILE * fp = fopen(v[3], "wb"); fwrite(o.data(), 4, o.size(), fp); fclose(fp);
    printf("MEANPUSH tokens %ld dims %zu normal_push %.4f average_push %.4f ratio %.4f gain %.4f\n", a.n, o.size(), a.norm/a.n, std::sqrt(q), std::sqrt(q)/(a.norm/a.n), (a.norm/a.n)/std::sqrt(q));
    llama_free(ctx); llama_model_free(m); return a.n > 0 ? 0 : 3;
}
