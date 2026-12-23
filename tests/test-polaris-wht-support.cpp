// Capability test only: does not launch a model, execute a shader or allocate GPU tensor storage.
#include "ggml.h"
#include "ggml-backend.h"
#include <cstdio>

int main() {
    ggml_backend_load_all();
    auto * vk = ggml_backend_dev_by_name("Vulkan0");
    auto * cpu = ggml_backend_dev_by_name("CPU");
    if (!vk || !cpu) { std::fprintf(stderr, "Need both Vulkan0 and CPU to run the regression.\n"); return 2; }
    auto * ctx = ggml_init({1024*1024, nullptr, true});
    if (!ctx) { return 3; }
    auto * x = ggml_new_tensor_2d(ctx, GGML_TYPE_F32, 128, 2);
    auto * scale = ggml_new_tensor_1d(ctx, GGML_TYPE_F32, 128);
    unsigned errors = 0;
    for (int dir = 0; dir <= 1; ++dir) {
        const int groups[] = {0, 32, 64, 128};
        for (int width : groups) for (int scaled = 0; scaled <= 1; ++scaled) {
            auto * op = ggml_turbo_wht(ctx,x,dir,width,scaled ? scale : nullptr);
            bool actual = ggml_backend_dev_supports_op(vk,op);
            bool fallback = ggml_backend_dev_supports_op(cpu,op);
            bool expected = (width == 0 || width == 128) && !scaled;
            std::printf("dir=%d group=%d scaled=%d vk=%d expected=%d cpu=%d\n",dir,width,scaled,actual,expected,fallback);
            errors += (actual != expected || !fallback);
        }
    }
    ggml_free(ctx);
    std::printf("WHT capability cases=16 mismatches=%u\n",errors);
    return errors ? 1 : 0;
}
