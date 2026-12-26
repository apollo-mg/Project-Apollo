#!/usr/bin/env python3
"""add_batch_mode.py PATH/examples/diffusion/diffusion-cli.cpp: adds a batch mode to llama.cpp PR 24423 (876a700c). With DG_BATCH=in.jsonl and DG_OUT=out.jsonl the model is loaded once and every line {"id", "prompt" (already rendered), "seed"} is answered by the program's own run_turn(); the raw
text (special tokens shown), the prompt's token ids, steps, blocks and milliseconds are written per line and flushed. Ids already in DG_OUT are skipped. Nothing in the generation path changes."""
import sys
p = sys.argv[1]; s = open(p).read()
def sub(a, b):
    global s
    assert s.count(a) == 1, (s.count(a), a); s = s.replace(a, b)
sub('#include "llama.h"\n', '#include "llama.h"\n#include <nlohmann/json.hpp>\n#include <cstdlib>\n#include <fstream>\n#include <set>\n')
sub('    auto run_turn = [&](const std::string & formatted_prompt) -> std::string {\n        std::vector<llama_token> prefix = common_tokenize(vocab, formatted_prompt,\n                                                          /*add special*/ true, /*parse special*/ true);\n',
    '    const bool batch_mode = getenv("DG_BATCH") != nullptr;\n    std::vector<llama_token> last_prompt_ids;\n    int last_response_tokens = 0;\n'
    '    auto run_turn = [&](const std::string & formatted_prompt) -> std::string {\n        std::vector<llama_token> prefix = common_tokenize(vocab, formatted_prompt,\n                                                          /*add special*/ true, /*parse special*/ true);\n        last_prompt_ids = prefix;\n')
sub('        return common_detokenize(vocab, response, false);\n    };\n', '        last_response_tokens = (int) response.size();\n        return common_detokenize(vocab, response, /*special*/ batch_mode);\n    };\n')
sub('    if (params.conversation_mode == COMMON_CONVERSATION_MODE_ENABLED) {\n', '''    if (batch_mode) {
        const char * out_path = getenv("DG_OUT");
        GGML_ASSERT(out_path && "DG_BATCH needs DG_OUT");
        std::set<std::string> done;
        { std::ifstream prev(out_path); std::string l; while (std::getline(prev, l)) { if (!l.empty()) { done.insert(nlohmann::json::parse(l).at("id").get<std::string>()); } } }
        std::ifstream in(bool(getenv("DG_BATCH")) ? getenv("DG_BATCH") : "");
        std::ofstream out(out_path, std::ios::app);
        std::string line;
        while (std::getline(in, line)) {
            if (line.empty()) { continue; }
            const auto j = nlohmann::json::parse(line);
            const std::string id = j.at("id").get<std::string>();
            if (done.count(id)) { continue; }
            eb_params.seed      = j.value("seed", 0);
            cb_data.steps_seen  = 0;
            cb_data.blocks_seen = 0;
            const int64_t t0 = ggml_time_us();
            const std::string text = run_turn(j.at("prompt").get<std::string>());
            nlohmann::ordered_json r;
            r["id"] = id; r["text"] = text; r["n_tokens"] = last_response_tokens; r["steps"] = cb_data.steps_seen; r["blocks"] = cb_data.blocks_seen;
            r["ms"] = (ggml_time_us() - t0) / 1000.0; r["seed"] = j.value("seed", 0); r["prompt_ids"] = last_prompt_ids;
            out << r.dump(-1, ' ', false, nlohmann::json::error_handler_t::replace) << "\\n";
            out.flush();
        }
    } else if (params.conversation_mode == COMMON_CONVERSATION_MODE_ENABLED) {
''')
open(p, "w").write(s); print("batch mode added")
