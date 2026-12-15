// SPDX-License-Identifier: Apache-2.0
// REIN wrapper around the pinned Arm astc-encoder 5.4.0 C API.
#include <cstddef>
#include <cstdint>
#include <limits>
#include <memory>

#include "astcenc.h"

namespace {
constexpr std::uint32_t kMaxDimension = 16384;
constexpr std::size_t kMaxPixels = 32u * 1024u * 1024u;
constexpr std::size_t kBytesPerAstcBlock = 16u;

struct ContextDeleter {
    void operator()(astcenc_context* context) const noexcept {
        if (context != nullptr) {
            astcenc_context_free(context);
        }
    }
};

using ContextPtr = std::unique_ptr<astcenc_context, ContextDeleter>;

// Unity's square ASTC LDR formats use these standard 2D block dimensions.
// Keep this list aligned with converter_bridge.py and the FFI regression test.
constexpr std::uint32_t kSupportedSquareBlocks[] = {4, 5, 6, 8, 10, 12};

bool is_supported_square_block(std::uint32_t block_size) noexcept {
    for (std::uint32_t supported : kSupportedSquareBlocks) {
        if (block_size == supported) {
            return true;
        }
    }
    return false;
}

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
    // The Python boundary validates the RGBA byte count before calling this
    // pointer-based ABI. Keep all size and geometry checks here as a second
    // line of defense before ASTC Encoder sees the buffers.
    if (rgba == nullptr || output == nullptr ||
        width == 0 || height == 0 ||
        width > kMaxDimension || height > kMaxDimension ||
        !is_supported_square_block(block_size) ||
        quality < 0.0f || quality > 100.0f ||
        !(quality == quality)) { // Reject NaN without depending on platform math.
        return ASTCENC_ERR_BAD_PARAM;
    }

    const std::size_t w = static_cast<std::size_t>(width);
    const std::size_t h = static_cast<std::size_t>(height);
    if (w > kMaxPixels / h || w * h > kMaxPixels) {
        return ASTCENC_ERR_BAD_PARAM;
    }

    const std::size_t block = static_cast<std::size_t>(block_size);
    const std::size_t blocks_x = (w + block - 1u) / block;
    const std::size_t blocks_y = (h + block - 1u) / block;

    // Check multiplication before computing the exact ASTC payload size.
    const std::size_t max_size = std::numeric_limits<std::size_t>::max();
    if (blocks_y == 0 ||
        blocks_x > max_size / blocks_y ||
        blocks_x * blocks_y > max_size / kBytesPerAstcBlock) {
        return ASTCENC_ERR_BAD_PARAM;
    }
    const std::size_t required =
        blocks_x * blocks_y * kBytesPerAstcBlock;
    if (output_capacity < required) {
        return ASTCENC_ERR_BAD_PARAM;
    }

    const astcenc_profile profile =
        linear_profile ? ASTCENC_PRF_LDR : ASTCENC_PRF_LDR_SRGB;

    astcenc_config config{};
    astcenc_error status = astcenc_config_init(
        profile,
        block_size, block_size, 1,
        quality,
        ASTCENC_FLG_USE_DECODE_UNORM8,
        &config
    );
    if (status != ASTCENC_SUCCESS) {
        return status;
    }

    astcenc_context* raw_context = nullptr;
    status = astcenc_context_alloc(&config, 1, &raw_context, nullptr);
    if (status != ASTCENC_SUCCESS) {
        return status;
    }
    ContextPtr context(raw_context);

    // astcenc_image uses a mutable void* slice API even though compression
    // only reads the source pixels. The caller-owned RGBA buffer remains alive
    // for the synchronous astcenc_compress_image call below.
    void* slices[1] = {const_cast<std::uint8_t*>(rgba)};
    astcenc_image image{
        width,
        height,
        1,
        ASTCENC_TYPE_U8,
        slices
    };
    const astcenc_swizzle swizzle{
        ASTCENC_SWZ_R,
        ASTCENC_SWZ_G,
        ASTCENC_SWZ_B,
        ASTCENC_SWZ_A
    };

    return astcenc_compress_image(
        context.get(),
        &image,
        &swizzle,
        output,
        required,
        0
    );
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
    return encode_impl(
        rgba, width, height, block_size, quality,
        linear_profile != 0, output, output_capacity
    );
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
    // Preserve the original ABI for older callers; legacy calls use sRGB.
    return encode_impl(
        rgba, width, height, block_size, quality,
        false, output, output_capacity
    );
}
