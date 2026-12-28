// DAO-NX (2026-12-28, gpu-fsr-shadows): Snapdragon Game Super Resolution 1 (Qualcomm, BSD-3-Clause, see
// sgsr1_LICENSE.txt) for the final pass's upscale (draw.cpp UiUpscaleSurfaceLocked, me2_renut_ui_upscale 3).
// Run 25 (handheld, GPU 460 MHz, a fight): EASU + RCAS took 5.85 ms of a 37 ms frame. SGSR reads one bilinear sample a
// pixel; only where the 2x2 texels around it differ (an edge) it gathers the green channel of the 12 nearest texels
// (four gathers), weights them with a Lanczos-2 approximation stretched by the local contrast, sharpens (EdgeSharpness,
// clamped to the four nearest texels) and adds the change of green to all three channels.
//
// From sgsr/v1/include/hlsl/sgsr1_mobile.h and sgsr1_shader_mobile.hlsl (github.com/SnapdragonStudios/snapdragon-gsr,
// v1), operation mode 1 (RGBA, green as the luma), without edge direction. Changes: half -> float (the Switch's
// shader compiler has no packed half-precision maths), the input size from the texture instead of a constant buffer,
// Renut's descriptor heap, the input's alpha kept (SGSR writes 1), and the deviation sum kept above 0 (a flat
// patch would divide by 0 and give NaN).
//   g_Push.textureIndex: the input (its whole texture), samplerIndex: linear clamp.
//   present_vs draws the fullscreen triangle (scale 1, translate 0); uv covers the input.
//
// Copyright (c) 2023, Qualcomm Innovation Center, Inc. All rights reserved.
// SPDX-License-Identifier: BSD-3-Clause
#include "utility.hlsli"

#define SGSR_EDGE_THRESHOLD (8.0 / 255.0)
#define SGSR_EDGE_SHARPNESS 2.0

float FastLanczos2(float x)
{
    float wA = x - 4.0;
    const float wB = x * wA - wA;
    wA *= wA;
    return wB * wA;
}

float2 WeightY(float dx, float dy, float c, float stdev)
{
    const float x = ((dx * dx) + (dy * dy)) * 0.5 + clamp(abs(c) * stdev, 0.0, 1.0);
    const float w = FastLanczos2(x);
    return float2(w, w * c);
}

float4 main(float4 position : SV_Position, float2 uv : TEXCOORD0) : SV_Target0
{
    const Texture2D<float4> source = g_Textures[NonUniformResourceIndex(g_Push.textureIndex)];
    const SamplerState linearClamp = g_Samplers[NonUniformResourceIndex(g_Push.samplerIndex)];
    uint width, height;
    source.GetDimensions(width, height);
    // SGSR's con1 / ViewportInfo: the input's texel size and size.
    const float4 con1 = float4(1.0 / float(width), 1.0 / float(height), float(width), float(height));

    float4 pix = source.SampleLevel(linearClamp, uv, 0.0);
    const float alpha = pix.a;

    const float2 imgCoord = (uv * con1.zw) + float2(-0.5, 0.5);
    const float2 imgCoordPixel = floor(imgCoord);
    float2 coord = imgCoordPixel * con1.xy;
    const float2 pl = imgCoord - imgCoordPixel;
    float4 left = source.GatherGreen(linearClamp, coord);

    const float edgeVote = abs(left.z - left.y) + abs(pix.g - left.y) + abs(pix.g - left.z);
    if (edgeVote > SGSR_EDGE_THRESHOLD)
    {
        coord.x += con1.x;

        float4 right = source.GatherGreen(linearClamp, coord + float2(con1.x, 0.0));
        float4 upDown;
        upDown.xy = source.GatherGreen(linearClamp, coord + float2(0.0, -con1.y)).wz;
        upDown.zw = source.GatherGreen(linearClamp, coord + float2(0.0, con1.y)).yx;

        const float mean = (left.y + left.z + right.x + right.w) * 0.25;
        left = left - mean;
        right = right - mean;
        upDown = upDown - mean;
        const float centre = pix.g - mean;

        const float sum = abs(left.x) + abs(left.y) + abs(left.z) + abs(left.w) + abs(right.x) + abs(right.y) +
                          abs(right.z) + abs(right.w) + abs(upDown.x) + abs(upDown.y) + abs(upDown.z) +
                          abs(upDown.w);
        const float sumMean = 1.014185e+01 / max(sum, 1.0e-5);
        const float stdev = sumMean * sumMean;

        float2 aWY = WeightY(pl.x, pl.y + 1.0, upDown.x, stdev);
        aWY += WeightY(pl.x - 1.0, pl.y + 1.0, upDown.y, stdev);
        aWY += WeightY(pl.x - 1.0, pl.y - 2.0, upDown.z, stdev);
        aWY += WeightY(pl.x, pl.y - 2.0, upDown.w, stdev);
        aWY += WeightY(pl.x + 1.0, pl.y - 1.0, left.x, stdev);
        aWY += WeightY(pl.x, pl.y - 1.0, left.y, stdev);
        aWY += WeightY(pl.x, pl.y, left.z, stdev);
        aWY += WeightY(pl.x + 1.0, pl.y, left.w, stdev);
        aWY += WeightY(pl.x - 1.0, pl.y - 1.0, right.x, stdev);
        aWY += WeightY(pl.x - 2.0, pl.y - 1.0, right.y, stdev);
        aWY += WeightY(pl.x - 2.0, pl.y, right.z, stdev);
        aWY += WeightY(pl.x - 1.0, pl.y, right.w, stdev);

        float finalY = aWY.y / aWY.x;
        const float max4 = max(max(left.y, left.z), max(right.x, right.w));
        const float min4 = min(min(left.y, left.z), min(right.x, right.w));
        finalY = clamp(SGSR_EDGE_SHARPNESS * finalY, min4, max4);

        const float deltaY = finalY - centre;
        pix.rgb = saturate(pix.rgb + deltaY);
    }
    return float4(pix.rgb, alpha);
}
