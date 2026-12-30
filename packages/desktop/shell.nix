{
  lib,
  mkShell,
  cargo,
  clippy,
  freetype,
  harfbuzz,
  libdrm,
  libinput,
  libxkbcommon,
  linux-pam,
  lld,
  pipewire,
  pkg-config,
  rust-analyzer,
  rust-bindgen,
  rustc,
  rustfmt,
  rustPlatform,
  seatd,
  shaderc,
  systemd,
  vulkan-headers,
  vulkan-loader,
  vulkan-validation-layers,
  wayland,
  wayland-protocols,
  wayland-scanner,
}:
let
  runtimeLibs = [
    freetype
    harfbuzz
    libdrm
    libinput
    libxkbcommon
    linux-pam
    pipewire
    seatd
    systemd
    vulkan-loader
    vulkan-validation-layers
    wayland
  ];
in
mkShell {
  name = "desktop";

  nativeBuildInputs = [
    cargo
    clippy
    lld
    pkg-config
    rust-analyzer
    rust-bindgen
    rustc
    rustfmt
    shaderc
    wayland-scanner
  ];

  buildInputs = runtimeLibs ++ [
    vulkan-headers
    wayland-protocols
  ];

  LD_LIBRARY_PATH = lib.makeLibraryPath runtimeLibs;
  VK_LAYER_PATH = "${vulkan-validation-layers}/share/vulkan/explicit_layer.d";
  RUST_SRC_PATH = "${rustPlatform.rustLibSrc}";
  NIX_DEVSHELL = "desktop";

  shellHook = ''
    case "''${PS1:-}" in
      *NIX_DEVSHELL*|*"(shell:desktop)"*) ;;
      *) PS1="(shell:desktop) ''${PS1:-}" ;;
    esac
  '';
}
