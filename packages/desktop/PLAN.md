# Desktop

Build one Rust workspace for the desktop I use every day. One project owns the
design, configuration, commands and release. Keep login, the compositor and
replaceable UI in separate processes so a bar crash leaves the session alive.

## First vertical slice

Run `desktop pick` under the existing Hyprland session. Read newline-delimited
UTF-8 from stdin, filter as I type, and write exactly one selection to stdout.
Enter accepts, Escape cancels with status 1 and no output, and errors use
stderr and status 2. Support free text for manual addresses. Exercise both
paths in [Pijpkijk](../../work/modules/audio/pijpkijk.nix) before retiring Wofi.
Keep device discovery and work-specific behavior in the work flake.

The first demo should let me change the scoring algorithm while the picker
is open. The query, current selection and keyboard focus must survive. Measure
cold start, key-to-frame latency, idle CPU, proportional memory and added Nix
closure against Wofi on the netbook. Repeat on battery for the full shell.

## Boundaries

| Part | Owns |
| --- | --- |
| `desktop-core` | Tiling, focus, workspace transitions, ranking and layout. Pure Rust, `#![no_std]`, `#![forbid(unsafe_code)]`, zero dependencies and no `alloc`. |
| Host | Event loop, real clocks, arenas, device and client handles, rendering resources, IPC and the last accepted state. |
| Bindings | Small local `*-sys` crates for raw C declarations. Safe adapters own lifetimes, callback removal and thread affinity. |
| Components | Picker, panel, wallpaper, audio, network, Bluetooth and layout policy. Each consumes events and emits bounded commands. |
| Login | Isolated greeter on a login backend such as greetd. Authentication stays with PAM. No user plugins or reload during login or lock. |

Feed the core borrowed input, typed IDs with generation counters, mutable
state slices and a caller-provided command buffer. Return the number written
or the space required. Reject incomplete transitions before committing them.
Never retain a foreign pointer in core state. Check the core independently on
a target without an allocator. Keep native libraries out of that build.

Start with libwayland-client, xkbcommon and a single text and drawing stack.
Use [layer shell](https://wayland.app/protocols/wlr-layer-shell-unstable-v1)
for panels and background surfaces. For the compositor, prototype against
one pinned wlroots release. Use a small C shim for unstable structs, macros
and listener lifetimes. Wrap libpipewire and one D-Bus library as needed.
Use Nix build inputs and runtime search paths for system shared libraries.
Record each new native dependency, its purpose and the alternatives it replaces.

## Reload contract

1. Start with one trusted, stateless ranking component as a Rust `cdylib`.
   Export a versioned `extern "C"` function table with `#[repr(C)]` records,
   fixed-width fields, explicit lengths and status codes. Keep Rust types,
   ownership, panics and callbacks inside their originating binary.
2. Build to a unique path. Load beside the old version, check ABI version,
   table size and capabilities, then replay a recorded input into scratch
   output. Reject invalid IDs, commands and incompatible state versions.
3. At a frame boundary, switch dispatch only after a successful trial.
   Drain in-flight calls before unloading. Forbid plugin threads, retained
   borrows and registered callbacks. Keep state in the host and retain the
   last good artifact. A native crash can still kill its host.
4. Use a supervised worker process for experimental code. Keep display
   sockets, client connections, input grabs, GPU ownership and session locks
   in stable code. Restart the session for changes to those foundations.
   Enable live reload only in development.

## Delivery order

| Milestone | Replace | Exit condition |
| --- | --- | --- |
| Picker | Wofi | Support stdin, application discovery, desktop entry launching and the reload demo. |
| Panel and background | Waybar, awww | Show workspaces, network, CPU, memory, battery, clock and tray. Reconnect after output changes. Use Hyprland IPC behind an adapter. |
| Controls | pwvucontrol, nm-applet, Blueman | Change volume and default devices, reconnect Wi-Fi and pair a headset. Keep PipeWire, NetworkManager and BlueZ as services. Handle secrets and pairing requests explicitly. |
| Nested compositor | Hyprland in a window | Map two clients, tile, float, move, focus and switch workspaces 1–9. Reuse shell components through the new IPC adapter. |
| Hardware session | Hyprland on a real seat | Verify Intel and NVIDIA, PRIME, fractional scaling, docking, suspend, lock, clipboard, XWayland, portals, screen sharing and both `grab` modes. |
| Login | GDM | Launch either the new session or the fallback, handle failed login and return cleanly after logout. Keep a working console recovery path. |

Add `package.nix` here with the first executable. Export it through flake-parts
and add an opt-in session under `modules/desktop/`. Keep the existing session
selectable until the hardware checklist passes. Move the workspace to its own
repository when it needs independent releases.

Read the [Rust ABI rules](https://doc.rust-lang.org/reference/items/external-blocks.html)
and [dynamic loader lifetime rules](https://man7.org/linux/man-pages/man3/dlopen.3.html)
before implementing reload.
