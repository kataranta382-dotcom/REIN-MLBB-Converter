#pragma once

#include <cstddef>
#include <cstdint>

enum astcenc_error : int {
    ASTCENC_SUCCESS = 0,
    ASTCENC_ERR_BAD_PARAM = 1,
    ASTCENC_ERR_OUT_OF_MEM = 2,
};

enum astcenc_profile : int {
    ASTCENC_PRF_LDR = 0,
    ASTCENC_PRF_LDR_SRGB = 1,
};

enum astcenc_type : int {
    ASTCENC_TYPE_U8 = 0,
};

enum astcenc_swz : int {
    ASTCENC_SWZ_R = 0,
    ASTCENC_SWZ_G = 1,
    ASTCENC_SWZ_B = 2,
    ASTCENC_SWZ_A = 3,
};

constexpr unsigned int ASTCENC_FLG_USE_DECODE_UNORM8 = 1u;

struct astcenc_config {};
struct astcenc_context {};

struct astcenc_image {
    unsigned int dim_x;
    unsigned int dim_y;
    unsigned int dim_z;
    astcenc_type data_type;
    void** data;
};

struct astcenc_swizzle {
    astcenc_swz r;
    astcenc_swz g;
    astcenc_swz b;
    astcenc_swz a;
};

extern unsigned int mock_config_calls;
extern unsigned int mock_context_allocations;
extern unsigned int mock_context_frees;
extern unsigned int mock_compress_calls;
extern unsigned int mock_last_block_x;
extern unsigned int mock_last_block_y;
extern unsigned int mock_last_block_z;
extern unsigned int mock_last_output_size;
extern float mock_last_quality;
extern astcenc_profile mock_last_profile;

astcenc_error astcenc_config_init(
    astcenc_profile profile,
    unsigned int block_x,
    unsigned int block_y,
    unsigned int block_z,
    float quality,
    unsigned int flags,
    astcenc_config* config
);

astcenc_error astcenc_context_alloc(
    const astcenc_config* config,
    unsigned int thread_count,
    astcenc_context** context,
    const astcenc_context* parent
);

void astcenc_context_free(astcenc_context* context);

astcenc_error astcenc_compress_image(
    astcenc_context* context,
    astcenc_image* image,
    const astcenc_swizzle* swizzle,
    std::uint8_t* output,
    std::size_t output_size,
    unsigned int thread_index
);
