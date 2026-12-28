#!/bin/bash
# DAO-NX: the host tools the Switch build compiles the renderer's own shaders with (gpu.cmake renut_host_shader):
# SPIRV-Cross and uam (app/thirdparty/uam, with the patches Lazarus carries) built for macOS. The macOS counterpart of
# tools/deko3d_build_tools.sh (Windows / MSYS2).
#
#   bash tools/mac/build_deko_tools.sh
#
# Output: out/deko3d_tools/spirv-cross-build/spirv-cross and out/deko3d_tools/uam-build/uam (never committed).
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tools/mac/env.sh"
OUT="$ROOT/out/deko3d_tools"
TAG=vulkan-sdk-1.4.304.0
mkdir -p "$OUT"
HOST=(-G Ninja -DCMAKE_BUILD_TYPE=Release
      -DCMAKE_C_COMPILER="$DAO_LLVM/bin/clang" -DCMAKE_CXX_COMPILER="$DAO_LLVM/bin/clang++"
      -DCMAKE_OSX_SYSROOT="$DAO_MACOS_SDK" -DCMAKE_EXE_LINKER_FLAGS=-fuse-ld=lld)

if [ ! -d "$OUT/SPIRV-Cross-$TAG" ]; then
  git clone -q --depth 1 --branch "$TAG" https://github.com/KhronosGroup/SPIRV-Cross.git "$OUT/SPIRV-Cross-$TAG"
fi
cmake -S "$OUT/SPIRV-Cross-$TAG" -B "$OUT/spirv-cross-build" "${HOST[@]}" \
  -DSPIRV_CROSS_ENABLE_TESTS=OFF -DSPIRV_CROSS_SHARED=OFF -DSPIRV_CROSS_ENABLE_C_API=OFF > "$OUT/tools.log"
cmake --build "$OUT/spirv-cross-build" --target spirv-cross -j "${JOBS:-8}" >> "$OUT/tools.log"

cmake -S "$ROOT/app/thirdparty/uam" -B "$OUT/uam-build" "${HOST[@]}" >> "$OUT/tools.log"
cmake --build "$OUT/uam-build" --target uam_tool -j "${JOBS:-8}" >> "$OUT/tools.log"

ls -la "$OUT/spirv-cross-build/spirv-cross" "$OUT/uam-build/uam"
"$OUT/uam-build/uam" --version || true
