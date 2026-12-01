ggml_cuda_init: found 2 CUDA devices (Total VRAM: 32538 MiB):
  Device 0: Tesla P100-PCIE-16GB, compute capability 6.0, VMM: yes, VRAM: 16269 MiB
  Device 1: Tesla P100-PCIE-16GB, compute capability 6.0, VMM: yes, VRAM: 16269 MiB
| model                          |       size |     params | backend    | ngl |            test |                  t/s |
| ------------------------------ | ---------: | ---------: | ---------- | --: | --------------: | -------------------: |
| qwen35 27B Q8_0                |  27.04 GiB |    27.32 B | CUDA       |  99 |           pp512 |        103.11 ± 0.06 |
| qwen35 27B Q8_0                |  27.04 GiB |    27.32 B | CUDA       |  99 |           tg128 |          9.84 ± 0.00 |

build: 33aeb17f8 (1932)
