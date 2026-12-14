#include "astcenc.h"

#include <cassert>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <iostream>
#include <limits>
#include <new>
#include <vector>

extern "C" int mlbb_astc_encode_rgba_profile(
    const std::uint8_t*, std::uint32_t, std::uint32_t, std::uint32_t,
    float, std::uint32_t, std::uint8_t*, std::size_t
);

extern "C" int mlbb_astc_encode_rgba(
    const std::uint8_t*, std::uint32_t, std::uint32_t, std::uint32_t,
    float, std::uint8_t*, std::size_t
);

unsigned int mock_config_calls = 0;
unsigned int mock_context_allocations = 0;
unsigned int mock_context_frees = 0;
unsigned int mock_compress_calls = 0;
unsigned int mock_last_block_x = 0;
unsigned int mock_last_block_y = 0;
unsigned int mock_last_block_z = 0;
unsigned int mock_last_output_size = 0;
float mock_last_quality = 0.0f;
astcenc_profile mock_last_profile = ASTCENC_PRF_LDR_SRGB;

astcenc_error astcenc_config_init(
    astcenc_profile profile,
    unsigned int block_x,
    unsigned int block_y,
    unsigned int block_z,
    float quality,
    unsigned int flags,
    astcenc_config*
) {
    ++mock_config_calls;
    mock_last_profile = profile;
    mock_last_block_x = block_x;
    mock_last_block_y = block_y;
    mock_last_block_z = block_z;
    mock_last_quality = quality;
    assert(flags == ASTCENC_FLG_USE_DECODE_UNORM8);
    return ASTCENC_SUCCESS;
}

astcenc_error astcenc_context_alloc(
    const astcenc_config*,
    unsigned int thread_count,
    astcenc_context** context,
    const astcenc_context*
) {
    if (thread_count != 1 || context == nullptr) {
        return ASTCENC_ERR_BAD_PARAM;
    }
    *context = new (std::nothrow) astcenc_context{};
    if (*context == nullptr) {
        return ASTCENC_ERR_OUT_OF_MEM;
    }
    ++mock_context_allocations;
    return ASTCENC_SUCCESS;
}

void astcenc_context_free(astcenc_context* context) {
    if (context != nullptr) {
        ++mock_context_frees;
        delete context;
    }
}

astcenc_error astcenc_compress_image(
    astcenc_context* context,
    astcenc_image* image,
    const astcenc_swizzle* swizzle,
    std::uint8_t* output,
    std::size_t output_size,
    unsigned int thread_index
) {
    if (context == nullptr || image == nullptr || swizzle == nullptr ||
        output == nullptr || image->data == nullptr || image->data[0] == nullptr ||
        image->dim_z != 1 || image->data_type != ASTCENC_TYPE_U8 ||
        thread_index != 0 ||
        swizzle->r != ASTCENC_SWZ_R || swizzle->g != ASTCENC_SWZ_G ||
        swizzle->b != ASTCENC_SWZ_B || swizzle->a != ASTCENC_SWZ_A) {
        return ASTCENC_ERR_BAD_PARAM;
    }
    const std::size_t blocks_x = (image->dim_x + mock_last_block_x - 1u) / mock_last_block_x;
    const std::size_t blocks_y = (image->dim_y + mock_last_block_y - 1u) / mock_last_block_y;
    const std::size_t expected = blocks_x * blocks_y * 16u;
    if (mock_last_block_z != 1 || output_size != expected) {
        return ASTCENC_ERR_BAD_PARAM;
    }
    ++mock_compress_calls;
    mock_last_output_size = static_cast<unsigned int>(output_size);
    for (std::size_t index = 0; index < output_size; ++index) {
        output[index] = 0xA5;
    }
    return ASTCENC_SUCCESS;
}

static std::size_t expected_astc_size(
    unsigned int width,
    unsigned int height,
    unsigned int block
) {
    return ((width + block - 1u) / block) *
           ((height + block - 1u) / block) * 16u;
}

static void test_supported_square_blocks() {
    constexpr unsigned int blocks[] = {4, 5, 6, 8, 10, 12};
    constexpr unsigned int width = 13;
    constexpr unsigned int height = 17;
    std::vector<std::uint8_t> rgba(width * height * 4u, 0x3C);

    for (unsigned int block : blocks) {
        const std::size_t required = expected_astc_size(width, height, block);
        std::vector<std::uint8_t> output(required, 0);
        const unsigned int configs_before = mock_config_calls;
        const int result = mlbb_astc_encode_rgba_profile(
            rgba.data(), width, height, block, 73.5f, 1,
            output.data(), output.size()
        );
        assert(result == ASTCENC_SUCCESS);
        assert(mock_config_calls == configs_before + 1);
        assert(mock_last_block_x == block);
        assert(mock_last_block_y == block);
        assert(mock_last_block_z == 1);
        assert(mock_last_profile == ASTCENC_PRF_LDR);
        assert(std::fabs(mock_last_quality - 73.5f) < 0.001f);
        assert(mock_last_output_size == required);
        for (std::uint8_t value : output) {
            assert(value == 0xA5);
        }
    }
}

static void test_legacy_abi_uses_srgb() {
    std::vector<std::uint8_t> rgba(4u * 4u * 4u, 0x7F);
    std::vector<std::uint8_t> output(expected_astc_size(4, 4, 4), 0);
    const int result = mlbb_astc_encode_rgba(
        rgba.data(), 4, 4, 4, 55.0f, output.data(), output.size()
    );
    assert(result == ASTCENC_SUCCESS);
    assert(mock_last_profile == ASTCENC_PRF_LDR_SRGB);
}

static void test_invalid_inputs_are_rejected_before_encoder_setup() {
    std::uint8_t pixel[4] = {0, 0, 0, 255};
    std::uint8_t output[64] = {};
    const unsigned int calls_before = mock_config_calls;

    assert(mlbb_astc_encode_rgba_profile(
        nullptr, 1, 1, 4, 50.0f, 0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 1, 1, 4, 50.0f, 0, nullptr, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 0, 1, 4, 50.0f, 0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 1, 1, 7, 50.0f, 0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 1, 1, 4, -0.1f, 0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 1, 1, 4, 100.1f, 0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 1, 1, 4, std::numeric_limits<float>::quiet_NaN(),
        0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 16385, 1, 4, 50.0f, 0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 8192, 4097, 4, 50.0f, 0, output, sizeof(output)
    ) == ASTCENC_ERR_BAD_PARAM);
    assert(mlbb_astc_encode_rgba_profile(
        pixel, 4, 4, 4, 50.0f, 0, output, 15
    ) == ASTCENC_ERR_BAD_PARAM);

    assert(mock_config_calls == calls_before);
}

int main() {
    test_supported_square_blocks();
    test_legacy_abi_uses_srgb();
    test_invalid_inputs_are_rejected_before_encoder_setup();
    assert(mock_context_allocations == mock_context_frees);
    assert(mock_compress_calls == 7);
    std::cout << "PASS: native ASTC FFI compiles and encodes block sizes 4, 5, 6, 8, 10, 12.\n";
    std::cout << "PASS: legacy ABI, sRGB/linear profiles, output sizing, and invalid-input guards.\n";
    return 0;
}
