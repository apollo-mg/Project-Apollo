#!/usr/bin/env python3
"""add_trace.py TREE: for the video only. With DG_TRACE=file, every denoising step writes one JSON line: the step, and for each canvas position the best-guess text and its entropy. Built in a separate tree; the test's program is not touched."""
import sys
T = sys.argv[1]
def ed(f, L):
    s = open(T + f).read()
    for a, b in L: assert s.count(a) == 1, (f, s.count(a), a[:60]); s = s.replace(a, b)
    open(T + f, "w").write(s)
ed("/examples/diffusion/diffusion.cpp", [("        // adaptive stop: argmax stable for stability_threshold steps AND confident (low mean entropy)\n", '''        if (const char * tf = getenv("DG_TRACE")) {
            const llama_vocab * tv = llama_model_get_vocab(llama_get_model(ctx)); nlohmann::json tj; tj["step"] = step_idx; tj["n_input"] = n_input;
            for (int32_t pos = 0; pos < (int32_t) argmax_canvas.size(); pos++) {
                char pc[256]; const int k = llama_token_to_piece(tv, argmax_canvas[pos], pc, sizeof(pc), 0, true);
                tj["w"].push_back(std::string(pc, k > 0 ? k : 0)); tj["e"].push_back(std::round(entropy[pos] * 1000.0) / 1000.0);
            }
            std::ofstream to(tf, std::ios::app); to << tj.dump(-1, ' ', false, nlohmann::json::error_handler_t::replace) << "\\n";
        }
        // adaptive stop: argmax stable for stability_threshold steps AND confident (low mean entropy)\n''')])
s = open(T + "/examples/diffusion/diffusion.cpp").read(); open(T + "/examples/diffusion/diffusion.cpp", "w").write("#include <nlohmann/json.hpp>\n#include <cmath>\n#include <cstdlib>\n#include <fstream>\n" + s)
ed("/examples/diffusion/diffusion-cli.cpp", [("            const int64_t t0 = ggml_time_us();\n            const std::string text", '            if (const char * tf = getenv("DG_TRACE")) { std::ofstream to(tf, std::ios::app); to << nlohmann::json{{"id", id}, {"seed", j.value("seed", 0)}}.dump() << "\\n"; }\n            const int64_t t0 = ggml_time_us();\n            const std::string text')])
print("trace added")
