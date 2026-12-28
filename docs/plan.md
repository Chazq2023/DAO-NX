# DAO-NX plan

*Dragon Age: Origins* (Xbox 360), statically recompiled for the Nintendo Switch, following the route
[Lazarus](../../reference/Lazarus) took for Mass Effect 2: ReXGlue codegen for the CPU, Renut (a Direct3D-level
renderer) on deko3d for the GPU, the SDK's Xbox 360 runtime for the rest.

## What we have (2026-12-28)

| | |
| :--- | :--- |
| Disc | one XGD2 disc image, 9,452 files, 6.9 GB (English, Spanish and Italian talk tables) |
| `default.xex` | title `454108C0`, media `186A1115`, version 0.0.0.1, 18.1 MB, AES + basic compression |
| Image | base `0x82000000`, entry `0x829E8698`, 19.8 MB loaded |
| XDK | **2.0.8276** (all static libraries); imports xam / xboxkrnl 2.0.8498 (200 + 314 imports) |
| Engine | BioWare **Eclipse**, not UE3: ERF/RIM containers, GFF data, NWScript-derived scripts |
| Audio | **FMOD** (`.fsb` banks, 1,747 files): XMA goes through the SDK's decoder |
| Video | **Bink** (`.bik`, 43 files): decoded on the CPU by the game's own linked code |
| Shaders | `packages/core/data/shaders.erf` (534 KB) and per-area `*.gpu.rim` (3,717 files), not yet opened |

The XDK sits between Banjo-Kazooie N&B (7645, the device layout Renut was written for) and ME2 (8955, Lazarus). The
D3D device layout should be close to both; every offset still has to be read from DAO's own code
(Lazarus `docs/d3d-map.md` shows how).

## What carries over from Lazarus, and what does not

| Part | Reuse |
| :--- | :--- |
| `sdk/` (ReXGlue fork, Horizon layer, kernel, XMA, input, VFS) | as is |
| `app/src/renut_engine` (renderer), `app/thirdparty` (plume, XenosRecomp, uam) | as is, then re-map the D3D hooks for XDK 8276 |
| `tools/` codegen and post-codegen passes, `tools/nx` Switch build, `forwarder/` | as is, ported from PowerShell/WSL to macOS shell |
| `app/sa2_manifest.toml`, `overrides.toml` | rewritten for DAO |
| `app/me2_src` (Umbra, UE3, Scaleform, ME1 import, PhysX) | dropped; DAO gets its own `app/dao_src` |
| `tools/deko/collect_shaders.sh` (UE3 packages) | replaced by an ERF/RIM shader collector |

Lazarus is GPL-3.0: the imported tree keeps its LICENSE, THIRD_PARTY_NOTICES and the SDK's BSD-3-Clause notices.

## Phases

1. **Toolchain (macOS, Intel).** Homebrew `cmake ninja llvm`; devkitPro's macOS installer (devkitA64, libnx, switch
   portlibs, deko3d); Python 3. Build host is macOS instead of Windows + WSL, so `codegen.ps1` and `build_switch.sh`
   need macOS versions.
2. **Import the base.** Bring in Lazarus's `sdk/`, `app/` (without `me2_src`), `tools/`, `shaders/`, `patches/`,
   `forwarder/`; fetch third-party sources; build `rexglue` with the `mac-amd64` preset.
3. **Codegen.** A DAO manifest, then iterate on function boundaries, jump tables and gaps (`overrides.toml`) until
   the generator runs clean and the output compiles.
4. **Host build boots.** The macOS build (plume on Vulkan via MoltenVK) runs the kernel side: file system mounts,
   threads, the first D3D calls in the log. Goal: Bioware logo / title screen, even if drawn wrongly.
5. **Renderer mapping.** Find DAO's ~35 XDK D3D functions, read the device layout for 8276, write `dao_hook_map.h`
   with instruction witnesses. Goal: a correct title screen through Renut.
6. **Shaders.** ERF/RIM reader, collect every shader container, XenosRecomp → SPIR-V → GLSL → DKSH; capture the
   shaders compiled at run time.
7. **Switch NRO.** devkitA64 build, Ryujinx first, then a real console. Goal: Ostagar / an origin story in game.
8. **Game work.** Saves, Switch glyphs, FMOD/XMA audio stability, performance (natives, PGO, culling), DLC,
   any title update.

## Decisions

- **Target: Title Update 7.** Our disc (media `186A1115`) + TU7's `default.xexp` (delta patch 0.0.0.1 → 0.0.7.1,
  image grows to 20,971,520 bytes) + 28 data files under `packages/core/patch/`. The TU zip carries one package per
  media ID; ours is `TU_12K2260_0000004000000.00000000001O1`.
- **No DLC for now.**
- **Build on this Mac** (Intel, macOS 15.1). Free space after clearing Docker images: ~35 GB.

## macOS toolchain

| | |
| :--- | :--- |
| cmake 4.5, ninja 1.13 | Python wheels in `../toolchain/venv/bin` (Homebrew has no Intel bottles: "Tier 3", builds from source) |
| LLVM 19.1.7 | official `macOS-X64` release in `../toolchain/LLVM-19.1.7-macOS-X64` (the last LLVM with an Intel macOS build); Apple clang 16's libc++ lacks `std::atomic_ref` |
| link | **lld** and the **system** libc++: Apple's `ld` aborts once LLVM's libLTO pulls in LLVM's libc++, and LLVM 19's own libc++ crashes in its iostream initialiser here (even a hello world, static or dylib) |

`. tools/mac/env.sh` sets this up; `bash tools/mac/build_rexglue.sh` builds the code generator and
`bash tools/mac/codegen.sh` translates the game (~7 min).
| devkitPro | macOS pacman installer + `dkp-pacman -S switch-dev switch-portlibs`: needs `sudo` |

This Mac's Command Line Tools have a stray `/Library/Developer/CommandLineTools/usr/include/c++/v1` holding only
`__cxx_version`: clang searches it instead of the SDK's libc++ and finds no headers. Removing that folder (sudo) or
passing `-nostdinc++ -isystem <SDK>/usr/include/c++/v1` fixes it.

## Reference ports

| Repo | Why |
| :--- | :--- |
| [Lazarus](../../reference/Lazarus) (ME2) | the route we follow; base of this tree |
| [masseffect-nx](https://github.com/nebadasSwifty/masseffect-nx) | the ME recompilation base Lazarus grew from: native renderer, shader scanner, natives framework |
| [Mgrr-nx](https://github.com/Spawnn-7/Mgrr-nx) | Metal Gear Rising on Switch, kin of mgr-nx-deko (Renut on deko3d) |
| [LostOdysseyRecomp](https://github.com/Ad0ky/LostOdysseyRecomp) | another Xbox 360 recompilation |
| [reblue](https://github.com/Ad0ky/reblue) | XenosRecomp fork (Lazarus uses reblue-XenosRecomp for shaders) |

## Status

- 2026-12-28: **codegen runs clean** on TU7 (0.0.7.1) with 5 overrides (`app/dao_overrides.toml`): 519 files,
  267 MB of C++ in `app/generated/`, ~4-7 min. Both codegen warnings were checked and are harmless for now:
  - "`sub_82306F10` is 2,175,072 bytes" is its **C++** size. It is one real function (0x82306F10-0x82330804,
    42,558 instructions, 7,687 calls, an 80 KB stack frame: a giant initialiser), one `blr`, the next function
    right after. It just gets a 2.2 MB translation unit to itself.
  - The five unresolved conditional branches (0x830773E4, 0x830846A8, 0x83090400, 0x83091400, 0x8309529C) are in
    MSVC EH funclets (`addi r31,r12,-N` entry, e.g. `sub_83077318`): `catch (...)` blocks that destroy the
    elements built so far and rethrow (`bl 0x82A9E458` with r3 = r4 = 0, apparently `_CxxThrowException`). The
    analyser gave the rethrow block to the parent function, so the funclet's copy ends in a `REX_FATAL`. Only
    reached if a constructor throws mid-loop; it fails loudly with its address if it ever happens.
- 2026-12-28: devkitPro installed (devkitA64 gcc 16.2.0, libnx, deko3d, uam, switch-portlibs).

## Open questions

- Where DAO's shaders really are (`shaders.erf`, the `.gpu.rim` files) and in what form.
