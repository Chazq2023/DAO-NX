# DAO-NX: the macOS (Intel) host toolchain. Source it: `. tools/mac/env.sh`
#
# Why these choices (docs/plan.md, "macOS toolchain"):
#  - cmake and ninja come from Python wheels: Homebrew has no Intel bottles on this macOS ("Tier 3").
#  - LLVM 19.1.7 (the last official macOS-X64 release) compiles: Apple clang 16's libc++ lacks std::atomic_ref.
#  - lld links: Apple's ld loads LLVM's libLTO, which pulls in LLVM's libc++ and aborts.
#  - The SYSTEM libc++ (/usr/lib/libc++.1.dylib) is linked: LLVM 19's own libc++ crashes in its iostream initialiser
#    on this machine, even for a one-line hello world, both statically and as a dylib.

DAO_TOOLCHAIN=${DAO_TOOLCHAIN:-/Users/charlie/Documents/recomp/dao/toolchain}
export DAO_LLVM=${DAO_LLVM:-$DAO_TOOLCHAIN/LLVM-19.1.7-macOS-X64}
export DAO_MACOS_SDK=${DAO_MACOS_SDK:-/Library/Developer/CommandLineTools/SDKs/MacOSX15.2.sdk}
export PATH="$DAO_TOOLCHAIN/venv/bin:$PATH"
export DEVKITPRO=${DEVKITPRO:-/opt/devkitpro}

for tool in "$DAO_LLVM/bin/clang++" "$DAO_TOOLCHAIN/venv/bin/cmake" "$DAO_TOOLCHAIN/venv/bin/ninja"; do
  [ -x "$tool" ] || echo "dao env: missing $tool (see docs/plan.md, macOS toolchain)" >&2
done
