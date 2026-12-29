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
| Shaders | `packages/core/data/shaders.erf` (534 KB): 499 compiled Xenos shaders (see Status); `*.gpu.rim` (3,717 files) are textures |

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
- **Awakening and the DLC come from the Ultimate Edition's disc 2** (user, 2026-12-28: all of it playable as on the
  console). The program stays this disc's `default.xex` + TU7, so the codegen does not change. Disc 2 (2026-12-29) is
  the Expansion Installer: its `default.xex` is only the installer and its title update is #6 (older than our #7). What
  it installs are eleven marketplace packages (STFS `PIRS`, content type `00000002`, title `454108C0`, one licence
  `FFFFFFFFFFFFFFFF` bits 1) in `content/0000000000000000/FFED2000/FFFFFFFF/`: Awakening (`E92188F5…`, 2 GB),
  Leliana's Song, The Golems of Amgarrak, Witch Hunt, The Darkspawn Chronicles, The Stone Prisoner, Warden's Keep,
  Return to Ostagar, Blood Dragon Armor, Feastday Gifts and Feastday Pranks (4 GB in all). Each holds one add-in
  folder (`DAO_PRC_EP_1`, `DAO_PRC_CP_3`, …) whose `manifest.xml` asks for `LicenseMask="0x00000001"`.
  The game already enumerates type 2 at boot (XamContentCreateEnumerator) and opens each package with
  XamContentCreateEx; the SDK answers from `/switch/dao-nx/dao/0000000000000000/454108C0/00000002/`. So:
  `python3 tools/dao_dlc_store.py "<disc 2>.iso"` (or the folder extract_iso.py made of it) unpacks the packages on
  the computer, writes their `.header` files (licence mask 1) and packs each into `<name>/<name>.nxpack` + `.nxidx`
  under `out/dlc_sd/switch/dao-nx/dao/` (33 files); that folder's `0000000000000000` goes into the card's
  `/switch/dao-nx/dao/`. DLC stays on the SD card under hbmenu and under the forwarder (only saves move).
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
- 2026-12-28, branch `app-build-dao`, **milestone 1: an NRO that boots and logs.**
  - `app/dao_src/`: DAO's entry point (`dao_main.cpp`: app name `dao`, so `dao.toml` / `dao.log`; the shader
    preparation screen before the guest starts), Switch saves (`dao_switch_save.cpp`, forwarder title ID
    `0144414F4E580000`), stubs. `app/me2_src` is no longer built (kept for reference until DAO has its own versions).
  - Renut built with **`DAO_RENUT_GAME_HOOKS=OFF`** (until phase 5): its hook sites were all ME2 (TU2) addresses,
    which in DAO hold unrelated functions; `banjo_renut_select.h` then declares the originals but overrides nothing.
    The renderer itself (deko3d, overlay, presenter) still starts. The game is expected to stop at its first GPU fence.
  - macOS build chain: `tools/mac/build_deko_tools.sh` (host SPIRV-Cross + uam for the renderer's own shaders),
    `python3 tools/fetch_app_thirdparty.py`, `bash tools/mac/build_switch.sh` (`DEV=1` default: no LTO; output
    `out/sd/switch/dao-nx/dao.nro`, ELF kept in `out/deployments/<sha>/`).
  - The NRO uses libnx's default icon: never the game's artwork in the repository.
  - **First NRO built** (2026-12-28, `out/sd/switch/dao-nx/dao.nro`, 74 MB, developer build, no LTO): all 519
    generated files compiled with devkitA64 and the link had no undefined symbols. The first full compile took about
    1.5 h on the i7-9750H (JOBS=6); a rebuild after an app change takes under a minute. Fixed on the way: the
    renderer's host shaders used Linux's `dxc` (now `dxc-macos` on macOS, `gpu.cmake`), and the build had no game
    shader table yet (`build_switch.sh` writes an empty one, layout 7, until the shader pipeline exists).
- 2026-12-28, **milestone 1 reached on the console** (runs 1-4, logs in `out/run*/`, never committed).
  - SD layout: `sdmc:/switch/dao-nx/dao.nro` + `game_root/` (the whole disc without `$SystemUpdate`, TU7's
    `default.xexp` next to `default.xex`, which the runtime applies at load, and its 25 files in
    `packages/core/patch/`), 6.5 GB, the largest file 643 MB (FAT32 is fine). Logs in `logs/`, saves in `dao/`, the
    file index in `cache/`. The first start lists the 9,452 files once (`cache/vfs_index_game_root.bin`).
  - `asset_pack_build = false` (DAO's built-in config): the console's single-file pack builder spent 90 s listing the
    folder only to give up, the data being over FAT32's 4 GB limit. A split pack built on the computer
    (`tools/build_asset_pack.py --split-mb 3072`) would still be mounted: a later load-time optimisation.
  - Runs 2 and 3 stopped at "Call to invalid or unregistered function" (0x82F1C5A0, then 0x82AC5F40): frameless
    leaves with no `.pdata` entry, reached only through a pointer (a sort comparator, a vtable slot), that the codegen
    had folded into the function before them. `tools/find_missed_entries.py` sweeps all code outside `.pdata`, splits
    it into functions and keeps those whose address is taken (171 vtable slots, 23 lis/addi pointers, the 24
    `.pdata`-end cases among them), leaving out switch cases after a computed `bctr` and anything with no reference.
    218 overrides added; the codegen then dropped 16 old entries that were labels inside the new functions (each
    checked: reached only by branches from its own function).
  - Run 4 (5.5 min, no crash, ended by closing it): the main thread, `Eclipse::Update`, `Eclipse::Streaming`,
    `Eclipse::WorkerThread0/1`, audio (mixing, silent) and Bink start; the game reads its data, the TU7 patch files,
    `guiexport.erf`, and opens the intro movies (`dragon_age_ea_logo.bik`, `edge_logo_withaudio.bik`,
    `dragon_age_main.bik`). Then **`DragonAge::Render` spins at 99.7 % of a core**: with the game hooks off its
    Direct3D talks to a GPU that never answers (`VdInitializeRingBuffer` etc. are ignored). Black screen, as expected.
  - Harmless failed opens: `E:\DAGame\BioWare\Dragon Age\...` (a BioWare developer PC path), `D:\packages\core\override\`
    and `data\sku.ini` (not on the disc). `UPDATE:\` is not mounted; the TU7 files are found through `D:` anyway. To
    check in phase 5: that every TU7 file is read from `packages/core/patch/`.
  - The shader preparation screen shows for 0.5 s (no game shaders yet), then the game starts.

- 2026-12-28, branch `shader-survey`: **where DAO's shaders are, and in what form.**
  - All of the game's shaders but two ship **compiled** in `packages/core/data/shaders.erf`: an ERF V2.1 archive
    (ASCII magic, the file count at 0x10, 44-byte entries from 0x20: name[32], offset, stored size, real size,
    little-endian) of 499 zlib-compressed `.fxo` files, 367 `*.psh.fxo` and 132 `*.vsh.fxo`. Each unpacks to the
    standard Xbox 360 shader container (0x102A1100 pixel / 0x102A1101 vertex, big-endian), the very blob
    `CreateVertexShader` / `CreatePixelShader` receive: Xenos microcode, 476 KB in all, the input XenosRecomp takes.
    460 are unique (39 names share a container). 498 pass the runtime's layout checks (`tools/deko/container_check.h`);
    `blendterrain.vsh.fxo` (48 bytes of microcode) has a vertex header 4 bytes shorter than the check allows, to look
    at in phase 6.
  - `tools/dao_extract_shaders.py` writes them in the dump layout of `tools/build_shader_library.sh`
    (`{vs|ps}_<XXH3-64 of the container>.bin`, as the runtime names a dump) plus `index.tsv`, into
    `out/shaders/dump/`. **No capture run is needed for them: the whole set converts on the computer from the disc.**
  - The other two: the **boot splash**'s vertex and pixel shaders are HLSL source in the XEX (0x821AE2A8,
    0x821AE430: a textured quad, `smpSplash` and `vPulseModifier`), compiled at run time by the D3DX compiler linked
    into the game (`vs_3_0` / `ps_3_0`). To provide them ahead of time in phase 6 (hand-written, or their microcode
    supplied for the compile call), since nothing may be compiled during play.
  - `*.gpu.rim` (3,717 files, 843 MB) hold `.xds` textures, not shaders. The UTF-16 `ERF V2.0` archives
    (`scripts.erf`, `designerscripts.*`) hold scripts. `.fxa` files are facial animation.

- 2026-12-28, branch `phase5-d3d-map`: **Renut's hooks on DAO's own Direct3D** (`DAO_RENUT_GAME_HOOKS` now `ON`).
  - `tools/dao_listing_index.py` indexes the generated listings by guest address (52,457 functions, 4.15 M
    instructions, each checked against the image's opcode and branch target; cached in `out/listing_index.pkl`).
    `tools/dao_d3d_map.py` pins every DAO Direct3D function by instructions of its own (a unique match in the
    statically linked block 0x82D88000-0x82DB0000), checks the render / sampler state tables (0x83224390, 101 entries;
    0x83224850, 20), and with `--write-header` writes `dao_hook_map.h`: an FNV-1a guard of each hooked or called
    function's first bytes in the TU7 image, checked once by the CreateDevice hook (38 guards; `KickOff` and
    `XGRegisterPixelShader` hash exactly as ME2's).
  - **The 290 "hook sites" were fewer than they looked.** Lazarus never builds `hooks/state.cpp` (N&B's render / sampler
    state setters at N&B's addresses: the game's own setters write the device shadows the draws read), nor
    `guest/widescreen.cpp` / `photo_capture.cpp`. ME2's live hooks are the 35 in its guard list; DAO's are 28 hooks plus
    the 10 functions the CreateDevice hook calls. The other hard-coded addresses in `d3d_native_state.cpp`,
    `resource.cpp` and `device.cpp` (N&B's state and format tables, caps, Fusion flag, export switches) are only reached
    from N&B's native hooks, which are never bound.
  - **Device layout: ME2's** (XDK 8955's, so N&B 0x2E30-0x3387 lies 8 bytes later) at every field read, e.g.
    allocation 24064, fields 10880/10888/10892/10896/10900/10908/10940-10942, 12444 (indices), 12448 (render targets),
    12464 (depth), 12536 (stream 0 stride), 12684 (scissor), 12716-12724 / 10932 / 10936 (predication), 12736-13192
    (tiling), 13232, 13444, 14944 / 14972 (critical sections), 16560 / 16568 (swaps submitted / displayed), 16712,
    16728 (side buffer, 4800 bytes), 21560 / 21564, 21588 / 21592, 23380 (41 words of -1), 23980.
  - **Signatures: N&B's where ME2's (8955) dropped arguments** (XDK 8276 is between them):
    `Direct3D_CreateDevice` takes all six (Adapter, DeviceType, pUnused, BehaviorFlags, pPresentationParameters,
    ppReturnedDeviceInterface) and returns the device through the last; `DrawIndexedVertices` keeps BaseVertexIndex;
    `ClearF` passes Stencil (r8) on to its core; `Resolve` keeps DestLevel (r8), DestSliceOrFace (r9) and pParameters,
    ClearStencil in the tenth argument slot (+92). The rest are ME2's (`BeginIndexedVertices`' nine arguments, the
    vertex shader bind reading pDecl+28, the ring callback writer's five, the shader objects' +872 / +32 / +24).
  - The CreateDevice hook (`DaoCreateDevice`, `hooks/device.cpp`) runs DAO's own creation without the GPU: D3D's
    allocator, the field set-up, then the hardware path's steps that only build device state (PM4 snippets,
    deferred-work queue, GPR buffers, XenonGpu_Initialize, InitializePresentationParameters, InitializeApiState, the
    viewport), the kernel's `VdGlobalDevice` slot by process type (0x82000938, or 0x8200093C for type 2). Left out:
    the engines' and interrupt set-up, the ring buffer, the swap set-up, EDRAM retraining. Device type 2 is left to
    DAO's code.
  - The draws and the Swap are plain Renut hooks: in Lazarus ME2's own game code installed those three and handed over.
  - `RENUT_GAME_HOOKS` only reaches the renderer and the app, not the generated code: switching it rebuilds the
    renderer alone (the first switch rebuilt everything once).

  - **Run 5** (logs in `out/run5/`): all 38 guards matched, then the record heap's 8 MB found no guest physical
    memory: DAO takes **all the physical memory it finds free but 6 MB** into one pool at start-up (`sub_826613C0`:
    `MmQueryStatistics`, then `XPhysicalAlloc(available - 0x600000, 64 KB pages)`), and sub-allocates from it. The
    CreateDevice hook failed, the game did not check, a worker thread called a null pointer. Fixed by reserving
    Renut's guest memory (record heap, ring sink and data, vertex / index scratch, fence: ~18 MB) as one **20 MB arena
    before the guest starts** (`records::ReserveArena`, from `LaunchModule` in `dao_main.cpp`): the game sizes its pool
    around it. The runtime gives the title the whole 512 MB less what is in use, ~30 MB more than a console did.
  - **Run 6** (logs in `out/run6/`, 2.5 min, closed by hand): **no crash, sound, input**. The intro movies play (heard),
    then the main menu and its music; the menus answer the pad. **A steady 30 fps** (5,521 swaps presented; render
    thread 0.3 ms, GPU 2.2 ms a frame), **0 draws**: every draw is skipped for want of its shader, so the screen stays
    black. Only warnings: 4 `D3DVertexShader_Bind ... the shader not known` (same cause) and BioWare's developer
    paths (`E:\DAGame\...`).
  - **The runtime's shader names match the disc extraction:** run 6 loaded 366 distinct shaders (90 vs, 276 ps) and
    captured each on the card (`/switch/dao-nx/shader_capture/{vs|ps}_<xxh3>.bin`); **364 are in `out/shaders/dump/`
    under the same name**. The other two (`vs_1d1bd3f9aa9cb2d1`, `ps_aeb3984f2e70a3c5`, the first two loaded) are the
    boot splash's, compiled at run time from HLSL: their microcode is in that capture folder.

## Next steps

1. Phase 6: convert `out/shaders/dump/` with XenosRecomp on the Mac (SPIR-V, GLSL, DKSH) into the renderer's shader
   table, plus the two splash shaders (from the run 6 capture). Goal: the main menu drawn.
2. Ultimate Edition disc 2 (Awakening + DLC): store built with `tools/dao_dlc_store.py` (2026-12-29); first console
   test pending.

## Open questions

- `blendterrain.vsh.fxo`'s short vertex header: what XenosRecomp makes of it.
