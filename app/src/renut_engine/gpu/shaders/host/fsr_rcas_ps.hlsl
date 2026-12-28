// DAO-NX (2026-12-28, optimisation phase: the user's "FSR high sharpening"): AMD FidelityFX Super Resolution 1 RCAS
// (ffx_fsr1.h, MIT, see ffx_fsr1_LICENSE.txt) over the final pass's EASU result (draw.cpp UiUpscaleSurfaceLocked):
// EASU upscales the tonemapped scene into a scratch texture of the output size, RCAS sharpens it 1:1 into the final
// pass's target, and the HUD / menus then draw over that.
//   g_Push.textureIndex: EASU's output (read 1:1 by pixel position, clamped to its size);
//   g_Push.param0: RCAS's sharpness as a linear amount, exp2(-stops) (FsrRcasCon's con.x; 1 = AMD's maximum).
//   present_vs draws the fullscreen triangle (scale 1, translate 0).
// Alpha passes through (FSR_RCAS_PASSTHROUGH_ALPHA).
#include "utility.hlsli"

#define A_GPU 1
#define A_HLSL 1
#include "ffx_a.h"

#define FSR_RCAS_F 1
#define FSR_RCAS_PASSTHROUGH_ALPHA 1
AF4 FsrRcasLoadF(ASU2 p)
{
    const Texture2D<float4> source = g_Textures[NonUniformResourceIndex(g_Push.textureIndex)];
    uint width, height;
    source.GetDimensions(width, height);
    const int2 last = int2(width, height) - 1;
    return source.Load(int3(clamp(int2(p), int2(0, 0), last), 0));
}
void FsrRcasInputF(inout AF1 r, inout AF1 g, inout AF1 b) {}
#include "ffx_fsr1.h"

float4 main(float4 position : SV_Position) : SV_Target0
{
    AF4 color;
    FsrRcasF(color.r, color.g, color.b, color.a, AU2(position.xy), AU4(asuint(g_Push.param0), 0u, 0u, 0u));
    return color;
}
