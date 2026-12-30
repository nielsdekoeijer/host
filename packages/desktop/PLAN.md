# Custom Single-Binary Desktop Environment Plan

## Vision

Replace the entire desktop stack on `host` (**Hyprland**, **GDM**, **Waybar**, **Wofi**, **Hyprlock**, **Hypridle**, **`grab`**, **`pwvucontrol`**, and notifications) with **one minimal executable**:

- **Language & style:** **Minimal Rust** — no `tokio`, no `async` runtime, no heavy proc-macro stacks. Flat state owned by the single event loop, generational handles/arenas for Wayland & Vulkan objects, `OwnedFd` for leak-free fd/dmabuf lifetimes, and thin FFI (`io-uring`, `ash`, plus small `extern "C"` shims).
- **1 `io_uring` event loop** driving Wayland, DRM/KMS, input, PipeWire, D-Bus, timers, signals, and filesystem watches.
- **Vulkan** renderer for compositing client buffers and drawing all built-in shell UI (bar, launcher, lockscreen, notifications, region selector) in a single render pass.
- **Zero-GDM boot flow:** Auto-login on TTY1 launches the compositor directly as unprivileged user `niels` (DRM/input fds granted via `libseat` / `logind`) starting in its **built-in `libpam` lockscreen**. Never run GPU drivers or the compositor as `root`.
- **Native PipeWire integration:** Audio graph, sink/source routing, mute, volume, and optional realtime meters driven directly from the same executable.

---

## Architecture

### 1. Unified `io_uring` Event Loop

Every subsystem exposes a pollable file descriptor registered via `IORING_OP_POLL_ADD` (`IORING_POLL_ADD_MULTI`), alongside `IORING_OP_TIMEOUT`, `signalfd`, `pidfd`, and `inotify`:

| Subsystem | FD Source | Handler |
| --- | --- | --- |
| Wayland server | `wl_event_loop_get_fd(wl_display_get_event_loop(dpy))` | `wl_event_loop_dispatch(loop, 0)` + `wl_display_flush_clients()` |
| PipeWire control | `pw_loop_get_fd(pw_loop)` | `pw_loop_iterate(pw_loop, 0)` |
| Display (DRM/KMS) | `/dev/dri/card*` (via `libseat`) | `drmHandleEvent()` (pageflip / vblank) |
| Input | `libinput_get_fd(li)` | `libinput_dispatch()` (keys, pointer, touch, idle timer reset) |
| Session / VT | `libseat_get_fd(seat)` | `libseat_dispatch(seat, 0)` |
| D-Bus (`logind`, NM, Notifications, Portal) | `sd_bus_get_fd(bus)` (`libsystemd`, no GLib) | `sd_bus_process(bus, nullptr)` |
| Local state & children | `inotify`, `udev` netlink, `pidfd` | `~/Mail` unread count, battery/AC, `.desktop` cache, child exit |

### 2. Boot, Lockscreen & Idle (Replacing GDM + Hyprlock + Hypridle)

- **TTY1 auto-login → locked compositor:** NixOS `getty@tty1` auto-logs in `niels` and execs the compositor with `--locked` (or unlocked immediately if the machine just booted past LUKS2).
- **In-compositor lockscreen:** While locked, input is never routed to client surfaces and only the lock overlay renders — eliminates external lockscreen crash-to-unlocked-desktop failure modes. Password verification uses `libpam` (`pam_authenticate`).
- **Idle & sleep:** Track last `libinput` event timestamp directly (5 min → lock; 10 min → KMS `ACTIVE=0` DPMS off). Hold a `logind` sleep inhibitor via `sd-bus` so `PrepareForSleep` commits a locked frame before suspend.

### 3. Rendering Backend (Atomic DRM/KMS + Direct Vulkan Scanout)

- **Do not use `VK_KHR_display`:** It bypasses `libseat` VT switching, multi-monitor hotplug, hardware cursors, and atomic DPMS control.
- **Production backend (zero `libgbm`):** Allocate scanout `VkImage`s directly in Vulkan using `VK_EXT_image_drm_format_modifier` (intersected with the KMS plane’s `IN_FORMATS` modifier list) + `VK_KHR_external_memory_fd`, export the `dmabuf` fd via `vkGetMemoryFdKHR`, register with `drmModeAddFB2WithModifiers`, and present via `drmModeAtomicCommit`. Works cleanly on both Intel ANV (`netbook`) and AMD RADV (`laptop`).
- **Client buffers:** `wl_shm` + zero-copy `zwp_linux_dmabuf_v1` via `VK_EXT_external_memory_dma_buf`, `VK_EXT_image_drm_format_modifier`, and `VK_KHR_sampler_ycbcr_conversion` (hardware video).
- **Explicit sync:** `linux-drm-syncobj-v1` mapped 1:1 to Vulkan timeline semaphores (`VK_KHR_external_semaphore_fd` + `VK_KHR_timeline_semaphore`) and KMS `IN_FENCE_FD` / `OUT_FENCE_FD`.
- **Multi-GPU PRIME (`laptop`):** Run Vulkan on the display-connected iGPU (AMD RADV on `laptop`; Intel ANV on `netbook`) and advertise `DRM_FORMAT_MOD_LINEAR` as a fallback modifier so NVIDIA offload apps import cleanly across GPUs.
- **Nested dev backend:** Keep a small ~200-line `VK_KHR_wayland_surface` backend so the compositor can be developed and debugged inside a normal Hyprland window with GDB and RenderDoc.

### 4. Required Wayland Protocols (Daily-Driver Minimum)

- **Core:** `wl_compositor`, `wl_shm`, `wl_subcompositor`, `wl_seat` (`libxkbcommon`), `wl_output`, `wl_data_device_manager` (clipboard + DnD), `zwp_primary_selection_v1`.
- **Window management:** `xdg-shell` (toplevels + popups), `xdg-decoration-unstable-v1` (server-side decorations).
- **GPU & HiDPI:** `zwp_linux_dmabuf_v1`, `linux-drm-syncobj-v1`, `wp_viewporter`, `wp_fractional_scale_v1` (`1.6` scale on `laptop`).
- **Gaming / pointer:** `wp_cursor_shape_v1`, `zwp_pointer_constraints_v1`, `zwp_relative_pointer_manager_v1`.
- **XWayland (Phase 4, for `laptop` Steam/legacy apps):** Spawn `Xwayland -rootless` on demand and poll an `xcb` fd in `io_uring`.

### 5. Built-In Shell UI (Replacing Waybar + Wofi + `grab` + Notifications + `pwvucontrol`)

- **Status bar:** Workspaces, clock, battery (`udev`/sysfs), Wi-Fi (`sd-bus` NetworkManager), PipeWire volume/sink/mic control, unread mail count (`inotify` on `~/Mail/koeijer/INBOX/new`).
- **Launcher:** Fuzzy search over cached `.desktop` files + `$PATH` (`inotify`-updated), launch via `posix_spawn`.
- **Notifications:** Implement `org.freedesktop.Notifications` on `sd-bus`, rendered as native Vulkan overlays.
- **Screenshots & recording:** Native region-select overlay over the compositor’s own framebuffer/dmabufs (PNG export via `libpng`/`stb`, MP4 recording via VA-API/NVENC).
- **Screen sharing (optional):** Publish a `pw_stream` dmabuf via PipeWire + `org.freedesktop.impl.portal.ScreenCast` over `sd-bus`.
- **Hardware keys:** Backlight via `logind` `SetBrightness` (`sd-bus`), media/volume directly via PipeWire, power profiles via `power-profiles-daemon`.

---

## The `wlroots` Trade-Off (Open Decision Point)

| Criterion | Pure From-Scratch (No `wlroots`) | Linking `wlroots` |
| --- | --- | --- |
| **Event loop & deps** | 100% pure `io_uring`, minimal deps, zero upstream API churn | Larger dep tree; `wlroots` breaks C API every minor release |
| **Vulkan control** | Full direct ownership of `VkDevice`, shaders, single-pass UI | `wlr_vk_renderer` abstracts Vulkan internals unless bypassed |
| **Time to daily driver** | Months (DRM/KMS hotplug, `xdg-shell` popups, clipboard, XWayland, NVIDIA PRIME quirks are substantial work) | Weeks (all 50+ protocols, DRM edge cases, and XWayland solved out of the box) |
| **Single executable + PipeWire + lockscreen** | Yes | Yes (`wlroots` is a library; `wl_event_loop_get_fd` still fits in `io_uring`) |

**Recommended strategy (Checkpoint at Milestone 2):**
1. **Start without `wlroots`** for Milestones 0–2 on `netbook` (single Intel GPU, no NVIDIA PRIME, no XWayland). This validates the `io_uring` + Vulkan + DRM/KMS core in minimal code.
2. **Re-evaluate after Milestone 2:** If implementing the remaining Wayland protocols (`xdg-shell` popups, clipboard MIME negotiation, multi-monitor hotplug, XWayland) feels rewarding, stay pure. If protocol plumbing becomes tedious, adopt `wlroots` strictly for backend/protocol/XWayland plumbing while keeping the single-binary architecture, PipeWire integration, and built-in shell.

---

## Workspace Layout (4 Crates, 1 Final Binary)

```text
packages/desktop/
├── util/         # Pure zero-dep typesystem: IDs (SurfaceId, OutputId), Event/Command enums,
│                 #   #[repr(C)] HostApi, explicit bump Arena/ArenaVec/ArenaStr, triple-buffer TLV codec
├── platform/     # Bare-minimum extern "C" wrappers + RAII Drop handles (libdrm, libseat,
│                 #   libinput, libxkbcommon, libwayland, libpipewire, sd-bus, libpam,
│                 #   freetype/harfbuzz) — compiled once and cached by Cargo
├── app/          # Hot-reloadable cdylib (dev) / static rlib (release):
│                 #   Vulkan renderer (ash), tiling/workspaces, bar, launcher, lockscreen, toasts
└── host/         # Final executable (main.rs): owns the single io_uring Io driver,
                  #   allocates mmap arenas + triple-buffered state memory, holds live platform
                  #   handles & C trampolines, and drives app via dlopen (dev) or static call (release)
```

### Memory Model (Explicit Bump Arenas, Zero Hot-Path `malloc`)
`host` reserves memory upfront via `mmap(MAP_PRIVATE | MAP_ANONYMOUS)` (demand-paged, page-aligned, avoids 8 MiB stack limits) and passes three explicit buffers into `app`:
1. **`perm_arena` (e.g. 64 MiB):** Session-lived fixed-capacity slotmaps (surfaces, outputs, workspaces), keybind tables, and font glyph tables.
2. **`frame_arena` (e.g. 8–16 MiB):** Per-frame scratch space for render command lists, Vulkan vertex/instance staging, layout rects, bar strings, and launcher matches — `frame_arena.reset()` (`offset = 0`) after every frame submit.
3. **`state_mem` (triple-buffered `memfd` / `$XDG_RUNTIME_DIR`):** Versioned TLV snapshots for `.so` hot-reload and crash recovery.

Keep standard system `malloc` for C libraries (`libwayland`, `libpipewire`, `ash`, etc.); inside `app` pass `&mut Arena` explicitly using stable Rust helpers in `util` (no `#[global_allocator]`, no nightly `allocator_api`).

*Bonus:* Because `app` receives `(HostApi, perm_arena, frame_arena, state_mem, events)` instead of touching kernel fds directly, unit & integration tests can drive `app` deterministically with a mock `HostApi` and in-memory buffers.

---

## Dependencies

### 1. Rust Crates (Minimal — 3 Direct Crates, Zero `tokio`/`async`)
- **`io-uring`:** Thin raw wrapper over Linux `io_uring` syscalls.
- **`ash`:** Raw 1:1 Vulkan bindings loading `libvulkan.so` dynamically with zero abstraction overhead.
- **`libc`:** Direct Linux syscalls (`memfd_create`, `inotify`, `signalfd`, `pidfd_open`, `dlopen`, `mmap`, `posix_spawn`).
- **C FFI strategy:** Hand-written thin `extern "C"` modules (or minimal `*-sys` crates where structs are large, e.g. DRM/PipeWire) linked via `pkg-config` in `build.rs` — zero proc-macro bloat, fast incremental builds, rock-solid on `nixos-unstable`.

### 2. Runtime System Libraries (Already Present on NixOS Desktops)

#### Input & Session Pipeline
`libseat` (opens `/dev/dri/card*` & `/dev/input/event*` unprivileged + coordinates VT switch) → plugged into `libinput`’s `open_restricted`/`close_restricted` callbacks (interprets raw evdev into pointer motion, touchpad gestures, and hardware keycodes; `libudev` handles device/battery/monitor hotplug) → `libxkbcommon` (pure in-memory translation of keycodes + modifiers into keysyms/UTF-8 and client keymap `memfd`s).

| Category | Nixpkgs Package / Library | Concrete Role | Needed From |
| --- | --- | --- | --- |
| **Graphics** | `vulkan-loader` (`libvulkan`) | Tiny ICD loader dispatching `ash` calls to Intel ANV / AMD RADV / Lavapipe + validation layers | Milestone 0 |
| **Display** | `libdrm` | `/dev/dri/card*` ioctls: connector/CRTC discovery, atomic pageflips, DPMS, hardware cursors, `dmabuf` FBs, syncobjs | Milestone 0 |
| **Wayland** | `wayland` (`libwayland-server`, `libwayland-client`) | Unix socket, wire marshalling, `SCM_RIGHTS` fd passing, client resource maps (`libwayland-client` for `--nested` mode only) | Milestone 0–1 |
| **Session** | `seatd` (`libseat`) | Permission broker opening DRM/evdev fds without root (over `logind`/`seatd`) and pausing/resuming DRM master on VT switch | Milestone 0 |
| **Input** | `libinput`, `udev` (`libudev`) | Turns raw `/dev/input/event*` streams into pointer motion, palm-rejected touchpad scroll/gestures, and keycodes; `libudev` notifies hotplug & battery/AC | Milestone 0 |
| **Keymaps** | `libxkbcommon` | Translates raw keycodes + modifiers into keysyms/UTF-8 (layouts, Compose, dead keys) and builds the keymap `memfd` for Wayland clients | Milestone 1 |
| **Auth** | `linux-pam` (`libpam`) | Verifies login password in built-in lockscreen via PAM without needing root or reading `/etc/shadow` | Milestone 2 |
| **Audio / Cast** | `pipewire` (`libpipewire-0.3`) | Pollable `pw_loop` fd in `io_uring` for sink/source/stream routing, volume/mute, and `pw_stream` `dmabuf` screen sharing | Milestone 2 |
| **System IPC** | `systemd` (`libsystemd` / `sd-bus`) | Zero-GLib D-Bus fd in `io_uring` for `logind` sleep lock & backlight (`SetBrightness`), NetworkManager Wi-Fi, `org.freedesktop.Notifications`, and ScreenCast portal | Milestone 2 |
| **UI Text** | `freetype`, `harfbuzz` | Shapes UTF-8/Nerd Font glyphs (`harfbuzz`) and rasterizes `.ttf`/`.otf` bitmaps (`freetype`) into a Vulkan texture atlas | Milestone 2 |
| **X11 Compat** | `xwayland`, `libxcb` | On-demand rootless `Xwayland` + async `libxcb` fd in `io_uring` for X11 WM focus/reparenting/clipboard (Steam on `laptop`) | Milestone 3 |
| **Recording** | `libva` | Direct hardware H.264/HEVC/AV1 encoding of Vulkan `dmabuf` frames for built-in screen recording | Milestone 3 |

### 3. Build & Dev-Only Dependencies (Not Shipped in Runtime Closure)
- **`rustc`, `cargo`, `rust-analyzer`, `clippy`, `rustfmt`, `lld`, `pkg-config`:** Minimal Rust toolchain provided via `devShells.desktop`.
- **`wayland-scanner`, `wayland-protocols`:** Official Wayland XML specs + scanner for `xdg-shell`, `linux-dmabuf-v1`, `linux-drm-syncobj-v1`, `fractional-scale-v1`, etc.
- **`shaderc` (or `glslang`):** Compiles GLSL shaders to SPIR-V at build time and on live shader reload.
- **`vulkan-validation-layers`, `renderdoc`, `gdb`/`lldb`:** DevShell debugging & Vulkan frame capture in `--nested` mode.
- **`mesa` (`lavapipe`):** Software Vulkan ICD for headless CI tests.

---

## Development, Testing & Hot-Reload Strategy

### Testing Pyramid
1. **Pure unit tests (`cargo test` — <0.1s, no GPU):** Keep tiling layout, focus stack, workspace state, lockscreen state machine, keybind dispatch, and triple-buffer TLV save/load as pure Rust logic decoupled from Vulkan/DRM.
2. **Nested window inside Hyprland (95% of daily dev):** Put display output behind a small `Backend` trait (`DrmBackend`, `NestedWaylandBackend`, `HeadlessBackend`). Run `cargo run -- --nested` using a ~200-line `VK_KHR_wayland_surface` backend so the compositor opens as a regular window inside Hyprland, exposes `WAYLAND_DISPLAY=wayland-myde`, and runs real apps (`WAYLAND_DISPLAY=wayland-myde ghostty`, `firefox`, `keepassxc`). Panics or Vulkan validation errors close only the nested window while Hyprland/Neovim stay untouched, with full GDB/LLDB and **RenderDoc** capture.
3. **Headless protocol tests (CI / `nix flake check`):** Offscreen `HeadlessBackend` (`lavapipe` software Vulkan or null target) + synthetic input injection verifying `xdg-shell` geometry, clipboard round-trips, lockscreen input-blocking guarantees, and `.so` hot-reload state restoration.
4. **VT2 bare-metal testing:** Test atomic DRM/KMS, `libseat` VT switching, hardware cursors, and DPMS safely on `Ctrl+Alt+F2` while Hyprland remains alive on VT1.
5. **NixOS QEMU VM test (`nixosTest`):** Boot a disposable NixOS VM with VirtIO-GPU to verify the full TTY1 auto-login → `--locked` `libpam` lockscreen → unlock → session boot flow before replacing GDM on bare metal.

### Hot Reloading & Crash-Resilient State
- **The Boundary Rule (Exe vs `.so`):**
  Anything that owns a live OS/driver identity or external connection stays on the **`exe` side** (never reloaded); anything that transforms state/events into draw commands, Vulkan pipelines, or policies lives on the **`.so` side** (hot-reloaded in dev, linked statically in release):

| Layer | Side | Owns | Reloadable? |
| --- | --- | --- | --- |
| **`BootConfig`** | `exe` (stable) | Startup/CLI flags (`--nested`, `--locked`, arena sizes, paths) | No (set once at boot) |
| **`Runtime` / `Platform`** | `exe` (stable) | `io_uring` outer loop, `PageBuffer`/`MagicBuffer`, `stdout`/`stderr`, `SignalFd`, `InotifyFd`, window/display creation (`wl_display`/`xdg_toplevel` or `libseat`+DRM/KMS), Vulkan foundation (`VkInstance`, `VkPhysicalDevice`, `VkDevice`, queues, `VkSurfaceKHR`, `VkSwapchainKHR`), server/input/audio/D-Bus handles + C callback trampolines + integer handle tables (`SurfaceId`, `BufferId`) | No (survives every reload without disconnecting clients or recreating the window) |
| **`AppState` + Render / Pipelines** | `.so` (`cdylib` in dev, `rlib` in release) | Tiling tree, workspaces, focus stack, keybind dispatch, animations, built-in shell UI (bar, launcher, lockscreen, toasts), Vulkan render loop, shaders (SPIR-V), `VkPipeline`s, command recording | **Yes** (`dlopen` from unique temp path; `VkPipeline`s rebuilt cleanly in `on_reload` using `Runtime`'s live `VkDevice`) |

- **Tier 1 — Config, theme & Vulkan shaders (always on):** Watch config and compiled SPIR-V shaders via `inotify` inside the `io_uring` loop; hot-swap keybinds, colors, and `VkPipeline`s on the next frame with zero client disconnect.
- **Tier 2 — Live code reload in dev builds (`dlopen` `cdylib`, Handmade Hero style):**
  - **`exe` side (`host` + stable `app` outer loop):** Owns `BootConfig`, `Runtime`, the single `io_uring` loop, `inotify` watch, and `dlopen` loader — never turned inside-out or torn down on reload.
  - **`.so` side (inner `shell` / render module):** Hot-reloaded on rebuild via unique temp path (`$XDG_RUNTIME_DIR/desktop-<gen>.so`), releasing the old `.so` only after the new one loads cleanly. Release builds link everything statically into **one single executable** (`#[cfg(feature = "hot-reload")]`).
  - **Triple-buffered state store (`memfd` / `$XDG_RUNTIME_DIR/de-state.bin`):**
    - Three alternating snapshot slots (A / B / C), each framed with `[magic, schema_version, generation, crc32, payload]`: one latest committed slot, one previous known-good fallback, and one active write slot. Enables lock-free, tear-free concurrent reads from external tools/watchdogs and guarantees crash-safe writes.
    - Backed by `$XDG_RUNTIME_DIR` (`tmpfs`, zero disk I/O) or systemd `FDSTORE=1` so state survives even a full `exe` crash; `exe` wraps `.so` calls in `catch_unwind` to roll back to the last good `.so` + snapshot without killing Wayland clients if a reloaded `.so` panics.
    - **Schema-safe serialization (no raw `mmap` structs):** Serialize `AppState` using a tagged/self-describing format (e.g. simple TLV field tags or CBOR/JSON with defaults) rather than raw struct byte dumps, so adding, removing, or reordering fields in `AppState` hot-reloads cleanly with zero ABI UB.
- **Why not `execve()` full-binary restart (like i3 on X11):** On Wayland the compositor *is* the display server, and `libwayland-server` cannot serialize its internal `wl_resource` object tables across `execve`. Tier 1 + Tier 2 delivers live reload without writing a custom Wayland wire-protocol serializer.

---

## Phased Milestones

### Milestone 0 — Bootable & Nested Skeleton
- `io_uring` event loop scaffold.
- Nested `VK_KHR_wayland_surface` backend + atomic DRM/KMS + direct Vulkan scanout backend (`libseat`).
- `libinput` handling (`Esc` exits cleanly, VT switch works).

### Milestone 1 — Self-Hosting on `netbook`
- `libwayland-server`, `wl_shm`, `zwp_linux_dmabuf_v1`, `xdg-shell`, `libxkbcommon`.
- Basic tiling layout (master/stack or BSP) + workspace switching.
- **Exit criteria:** Launch **Ghostty + Neovim** inside the compositor and develop the compositor inside itself.

### Milestone 2 — Daily Driver on `netbook` (Replaces Hyprland/GDM/Waybar/Wofi/Hyprlock)
- Clipboard (`wl_data_device`, `zwp_primary_selection`), `xdg-decoration`, `xdg-shell` popups (Firefox/Chromium/KeePassXC).
- Built-in **`libpam` lockscreen** + TTY1 auto-login `--locked` flow + idle/DPMS + `logind` sleep inhibitor.
- Built-in **bar** (with **PipeWire** volume/sink control + `~/Mail` unread count), **launcher**, **notifications**, and **screenshot/recording**.
- **Decision checkpoint:** Stay pure vs. pull in `wlroots` for Milestone 3/4 protocol heavy lifting.

### Milestone 3 — Full Fleet (`laptop` + `bogo`)
- `wp_fractional_scale_v1` (`1.6` scale), multi-monitor hotplug, hardware cursors.
- `linux-drm-syncobj-v1` + cross-GPU NVIDIA PRIME dmabuf import.
- `XWayland` + pointer constraints / relative pointer (Steam & games on `laptop`).
- PipeWire ScreenCast portal for browser/call screen sharing.

---

## NixOS Integration (`host`)

- Develop inside `packages/desktop/` using `devShells.desktop` (`packages/desktop/shell.nix` + `packages/desktop/.envrc`).
- Package the binary at `packages/desktop/package.nix`, export it from `lib/machines.nix`, and add an opt-in NixOS module under `modules/desktop/`.
- Test on VT2 alongside GDM/Hyprland before replacing `modules/desktop/desktop.nix`.
