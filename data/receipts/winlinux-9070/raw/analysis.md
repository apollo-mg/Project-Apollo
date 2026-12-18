| model | backend | test | depth | L1 | W1 | L2 | drift | W/L | verdict |
|---|---|---|---|---|---|---|---|---|---|
| M1 | vk | pp512 | 0 | 2956.9 | 2880.6 | 2946.3 | 0.4% | 0.976 | no difference resolved |
| M1 | vk | tg128 | 0 | 72.9 | 71.8 | 72.7 | 0.3% | 0.986 | no difference resolved |
| M1 | vk | pp512 | 8192 | 2567.6 | 2453.7 | 2566.1 | 0.1% | 0.956 | Windows slower |
| M1 | vk | tg128 | 8192 | 68.8 | 67.7 | 68.6 | 0.3% | 0.986 | no difference resolved |
| M1 | hip | pp512 | 0 | 2649.4 | 2679.0 | 2647.5 | 0.1% | 1.012 | no difference resolved |
| M1 | hip | tg128 | 0 | 67.9 | 71.0 | 67.7 | 0.2% | 1.047 | Windows faster |
| M1 | hip | pp512 | 8192 | 1803.1 | 1797.3 | 1804.7 | 0.1% | 0.996 | no difference resolved |
| M1 | hip | tg128 | 8192 | 63.1 | 65.4 | 63.0 | 0.2% | 1.038 | Windows faster |
| M2 | vk | pp512 | 0 | 6732.7 | 6362.9 | 6690.5 | 0.6% | 0.948 | Windows slower |
| M2 | vk | tg128 | 0 | 200.0 | 192.9 | 199.9 | 0.1% | 0.965 | Windows slower |
| M2 | vk | pp512 | 8192 | 5848.1 | 4935.2 | 5829.1 | 0.3% | 0.845 | Windows slower |
| M2 | vk | tg128 | 8192 | 186.1 | 179.7 | 185.8 | 0.2% | 0.966 | Windows slower |
| M2 | hip | pp512 | 0 | 6128.8 | 5963.1 | 6121.0 | 0.1% | 0.974 | no difference resolved |
| M2 | hip | tg128 | 0 | 155.4 | 170.1 | 155.0 | 0.3% | 1.096 | Windows faster |
| M2 | hip | pp512 | 8192 | 5170.4 | 4957.8 | 5170.1 | 0.0% | 0.959 | Windows slower |
| M2 | hip | tg128 | 8192 | 146.2 | 156.6 | 146.2 | 0.0% | 1.071 | Windows faster |
