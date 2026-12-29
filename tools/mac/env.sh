# DAO-NX: the macOS (Intel) host toolchain. Source it: `. tools/mac/env.sh`
#
# Why these choices (docs/plan.md, "macOS toolchain"):
#  - cmake and ninja come from Python wheels: Homebrew has no Intel bottles on this macOS ("Tier 3").
#  - LLVM 19.1.7 (the last official macOS-X64 release) compiles: Apple clang 16's libc++ lacks std::atomic_ref.
#  - lld links: Apple's ld loads LLVM's libLTO, which pulls in LLVM's libc++ and aborts.
#  - The SYSTEM libc++ (/usr/lib/libc++.1.dylib) is linked: LLVM 19's own libc++ crashes in its iostream initialiser
#    on this machine, even for a one-line hello world, both statically and as a dylib.

#
# The toolchain folder (README, "Building"): DAO_TOOLCHAIN, by default a folder called toolchain next to the repository
# (<parent>/DAO-NX and <parent>/toolchain), holding venv/ (cmake, ninja, xxhash) and LLVM-19.1.7-macOS-X64/.
# The macOS SDK: DAO_MACOS_SDK, by default 15.2 when the Command Line Tools have it (the tested one), else the
# current one (xcrun --show-sdk-path).
_dao_root=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." && pwd)
DAO_TOOLCHAIN=${DAO_TOOLCHAIN:-$(cd "$_dao_root/.." && pwd)/toolchain}
export DAO_LLVM=${DAO_LLVM:-$DAO_TOOLCHAIN/LLVM-19.1.7-macOS-X64}
if [ -z "${DAO_MACOS_SDK:-}" ]; then
  if [ -d /Library/Developer/CommandLineTools/SDKs/MacOSX15.2.sdk ]; then
    DAO_MACOS_SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX15.2.sdk
  else
    DAO_MACOS_SDK=$(xcrun --show-sdk-path 2>/dev/null || true)
  fi
fi
export DAO_MACOS_SDK
unset _dao_root
export PATH="$DAO_TOOLCHAIN/venv/bin:$PATH"
export DEVKITPRO=${DEVKITPRO:-/opt/devkitpro}

for tool in "$DAO_LLVM/bin/clang++" "$DAO_TOOLCHAIN/venv/bin/cmake" "$DAO_TOOLCHAIN/venv/bin/ninja"; do
  [ -x "$tool" ] || echo "dao env: missing $tool (see docs/plan.md, macOS toolchain)" >&2
done
