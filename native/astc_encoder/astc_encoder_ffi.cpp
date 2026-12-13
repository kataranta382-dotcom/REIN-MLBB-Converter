// SPDX-License-Identifier: Apache-2.0
// REIN wrapper around Arm astc-encoder 5.4.0.
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <limits>
#include "astcenc.h"

namespace {
constexpr std::uint32_t kMaxDimension = 16384;
constexpr std::size_t kMaxPixels = 32u * 1024u * 1024u;

int encode_impl(
    const std::uint8_t* rgba,
    std::uint32_t width,
    std::uint32_t height,
    std::uint32_t block_size,
    float quality,
    bool linear_profile,
    std::uint8_t* output,
    std::size_t output_capacity
) {
    if (!rgba || !output || width == 0 || height == 0 ||
        width > kMaxDimension || height > kMaxDimension ||
        (block_size != 4 && block_size != 6 && block_size != 8) ||
        !std::isfinite(quality) || quality < 0.0f || quality > 100.0f) {
        return ASTCENC_ERR_BAD_PARAM;
    }

    const std::size_t pixels = static_cast<std::size_t>(width) * height;
    if (pixels > kMaxPixels) {
        return ASTCENC_ERR_BAD_PARAM;
    }
    const std::size_t blocks_x =
        (static_cast<std::size_t>(width) + block_size - 1) / block_size;
    const std::size_t blocks_y =
        (static_cast<std::size_t>(height) + block_size - 1) / block_size;
    if (blocks_y == 0 ||
        blocks_x > std::numeric_limits<std::size_t>::max() / blocks_y / 16) {
        return ASTCENC_ERR_BAD_PARAM;
    }
    const std::size_t required = blocks_x * blocks_y * 16;
    if (output_capacity < required) {
        return ASTCENC_ERR_BAD_PARAM;
    }

    astcenc_config config{};
    const astcenc_profile profile = linear_profile ? ASTCENC_PRF_LDR : ASTCENC_PRF_LDR_SRGB;
    astcenc_error status = astcenc_config_init(
        profile, block_size, block_size, 1, quality,
        ASTCENC_FLG_USE_DECODE_UNORM8, &config
    );
    if (status != ASTCENC_SUCCESS) {
        return status;
    }

    astcenc_context* context = nullptr;
    status = astcenc_context_alloc(&config, 1, &context, nullptr);
    if (status != ASTCENC_SUCCESS) {
        return status;
    }

    void* slices[1] = {const_cast<std::uint8_t*>(rgba)};
    astcenc_image image{width, height, 1, ASTCENC_TYPE_U8, slices};
    astcenc_swizzle swizzle{
        ASTCENC_SWZ_R, ASTCENC_SWZ_G, ASTCENC_SWZ_B, ASTCENC_SWZ_A
    };
    status = astcenc_compress_image(
        context, &image, &swizzle, output, required, 0
    );
    astcenc_context_free(context);
    return status;
}
} // namespace

extern "C" __attribute__((visibility("default")))
int mlbb_astc_encode_rgba_profile(
    const std::uint8_t* rgba,
    std::uint32_t width,
    std::uint32_t height,
    std::uint32_t block_size,
    float quality,
    std::uint32_t linear_profile,
    std::uint8_t* output,
    std::size_t output_capacity
) {
    return encode_impl(rgba, width, height, block_size, quality,
                       linear_profile != 0, output, output_capacity);
}

extern "C" __attribute__((visibility("default")))
int mlbb_astc_encode_rgba(
    const std::uint8_t* rgba,
    std::uint32_t width,
    std::uint32_t height,
    std::uint32_t block_size,
    float quality,
    std::uint8_t* output,
    std::size_t output_capacity
) {
    return encode_impl(rgba, width, height, block_size, quality,
                       false, output, output_capacity);
}
