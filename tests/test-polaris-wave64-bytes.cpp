#include "ggml.h"
#include "ggml-alloc.h"
#include "ggml-backend.h"

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>

static bool test_unit_basis(const char * name) {
    ggml_backend_t backend = ggml_backend_init_by_name(name, nullptr);
    if (!backend) {
        return false;
    }
    ggml_context * ctx = ggml_init({1024*1024, nullptr, true});
    if (!ctx) {
        ggml_backend_free(backend);
        return false;
    }

    ggml_tensor * dst = ggml_new_tensor_2d(ctx, GGML_TYPE_TURBO3_0, 128, 1);
    ggml_tensor * src = ggml_new_tensor_2d(ctx, GGML_TYPE_F32, 128, 1);
    ggml_tensor * idx = ggml_new_tensor_1d(ctx, GGML_TYPE_I32, 1);
    ggml_tensor * out = ggml_set_rows(ctx, dst, src, idx);
    ggml_cgraph * graph = ggml_new_graph(ctx);
    ggml_build_forward_expand(graph, out);
    ggml_backend_buffer_t buffer = ggml_backend_alloc_ctx_tensors(ctx, backend);
    if (!buffer) {
        ggml_free(ctx);
        ggml_backend_free(backend);
        return false;
    }

    std::array<float, 128> input{};
    input[0] = 1;
    const int32_t row = 0;
    ggml_backend_tensor_set(src, input.data(), 0, sizeof(input));
    ggml_backend_tensor_set(idx, &row, 0, sizeof(row));

    // For the first unit vector, the rotated components are -S2[t]/sqrt(128).
    // Their indices are 2 or 5; the packed signs differ across the Wave64 halves.
    constexpr uint8_t quant[] = {
        0xAA,0x69,0x56,0x56,0x5A,0x66,0x96,0xA9,0x5A,0x59,0x55,0x6A,0xA6,0x96,0x55,0xA5,
        0x66,0x95,0x99,0xA5,0x99,0x66,0x95,0x65,0xA6,0x96,0x99,0x96,0x99,0x66,0x56,0x65
    };
    constexpr uint8_t signs[] = {
        0x90,0xEE,0xAC,0x16,0xDC,0x8F,0x62,0x3F,0x7A,0x35,0xA5,0xB7,0x62,0x65,0xA5,0xBE
    };
    std::array<uint8_t, sizeof(ggml_fp16_t) + sizeof(quant) + sizeof(signs)> actual{};
    float norm = 0;
    bool quant_match = false;
    bool signs_match = false;
    bool ok = ggml_nbytes(out) == actual.size() &&
              ggml_backend_graph_compute(backend, graph) == GGML_STATUS_SUCCESS;
    if (ok) {
        ggml_backend_synchronize(backend);
        ggml_backend_tensor_get(out, actual.data(), 0, actual.size());
        ggml_fp16_t h;
        std::memcpy(&h, actual.data(), sizeof(h));
        norm = ggml_fp16_to_fp32(h);
        quant_match = std::memcmp(quant, actual.data() + sizeof(h), sizeof(quant)) == 0;
        signs_match = std::memcmp(signs, actual.data() + sizeof(h) + sizeof(quant), sizeof(signs)) == 0;
        ok = quant_match && signs_match && std::isfinite(norm) && std::fabs(norm - 1.322743f) < 0.002f;
    }
    std::printf("%s unit-basis norm %.6f; quant bytes match %d; sign bytes match %d: %s\n",
                name, norm, quant_match, signs_match, ok ? "PASS" : "FAIL");

    ggml_backend_buffer_free(buffer);
    ggml_free(ctx);
    ggml_backend_free(backend);
    return ok;
}

int main() {
    ggml_backend_load_all();
    const bool cpu = test_unit_basis("CPU");
    const bool vk = test_unit_basis("Vulkan0");
    return cpu && vk ? 0 : 1;
}
