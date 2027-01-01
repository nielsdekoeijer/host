use std::env;
use std::fs;
use std::path::PathBuf;
use std::process::Command;

fn run(cmd: &mut Command) {
    let status = cmd
        .status()
        .unwrap_or_else(|e| panic!("failed to run {cmd:?}: {e}"));
    assert!(status.success(), "command failed: {cmd:?}");
}

fn pkg_config(args: &[&str]) -> String {
    let out = Command::new("pkg-config")
        .args(args)
        .output()
        .expect("failed to execute pkg-config");
    assert!(out.status.success(), "pkg-config {args:?} failed");
    String::from_utf8(out.stdout).expect("utf-8").trim().to_string()
}

fn main() {
    let out_dir = PathBuf::from(env::var("OUT_DIR").expect("OUT_DIR"));
    let wp_dir = pkg_config(&["--variable=pkgdatadir", "wayland-protocols"]);
    let xdg_xml = PathBuf::from(wp_dir).join("stable/xdg-shell/xdg-shell.xml");

    let xdg_h = out_dir.join("xdg-shell-client-protocol.h");
    let xdg_c = out_dir.join("xdg-shell-protocol.c");
    let wrapper_h = out_dir.join("wayland_wrapper.h");
    let static_fns_c = out_dir.join("wayland_static_fns.c");
    let bindings_rs = out_dir.join("wayland.rs");

    run(Command::new("wayland-scanner")
        .arg("client-header")
        .arg(&xdg_xml)
        .arg(&xdg_h));
    run(Command::new("wayland-scanner")
        .arg("public-code")
        .arg(&xdg_xml)
        .arg(&xdg_c));

    fs::write(
        &wrapper_h,
        "#include <wayland-client.h>\n#include \"xdg-shell-client-protocol.h\"\n",
    )
    .expect("write wrapper header");

    let cflags = pkg_config(&["--cflags", "wayland-client"]);
    let cflag_list: Vec<&str> = cflags.split_whitespace().collect();

    run(Command::new("bindgen")
        .arg(&wrapper_h)
        .args([
            "--use-core",
            "--ctypes-prefix",
            "core::ffi",
            "--no-layout-tests",
            "--experimental",
            "--wrap-static-fns",
            "--wrap-static-fns-path",
        ])
        .arg(&static_fns_c)
        .args([
            "--allowlist-function",
            "wl_.*|xdg_.*",
            "--allowlist-type",
            "wl_.*|xdg_.*",
            "--allowlist-var",
            "wl_.*|xdg_.*|WL_.*|XDG_.*",
            "-o",
        ])
        .arg(&bindings_rs)
        .arg("--")
        .arg("-I")
        .arg(&out_dir)
        .args(&cflag_list));

    let xdg_o = out_dir.join("xdg-shell-protocol.o");
    let static_fns_o = out_dir.join("wayland_static_fns.o");
    let lib_a = out_dir.join("libwayland_bindings.a");

    run(Command::new("cc")
        .args(["-c", "-O2", "-fPIC"])
        .args(&cflag_list)
        .arg("-I")
        .arg(&out_dir)
        .arg(&xdg_c)
        .arg("-o")
        .arg(&xdg_o));

    run(Command::new("cc")
        .args(["-c", "-O2", "-fPIC"])
        .args(&cflag_list)
        .arg("-I")
        .arg(&out_dir)
        .arg(&static_fns_c)
        .arg("-o")
        .arg(&static_fns_o));

    run(Command::new("ar")
        .arg("rcs")
        .arg(&lib_a)
        .arg(&xdg_o)
        .arg(&static_fns_o));

    println!("cargo:rustc-link-search=native={}", out_dir.display());
    println!("cargo:rustc-link-lib=static=wayland_bindings");

    for flag in pkg_config(&["--libs", "wayland-client"]).split_whitespace() {
        if let Some(dir) = flag.strip_prefix("-L") {
            println!("cargo:rustc-link-search=native={dir}");
        } else if let Some(lib) = flag.strip_prefix("-l") {
            println!("cargo:rustc-link-lib={lib}");
        }
    }

    generate_libseat_bindings(&out_dir);
    emit_link_flags("libseat");
}

fn generate_libseat_bindings(out_dir: &PathBuf) {
    let wrapper_h = out_dir.join("libseat_wrapper.h");
    let bindings_rs = out_dir.join("libseat.rs");

    fs::write(&wrapper_h, "#include <libseat.h>\n").expect("write libseat wrapper header");

    let cflags = pkg_config(&["--cflags", "libseat"]);
    let cflag_list: Vec<&str> = cflags.split_whitespace().collect();

    run(Command::new("bindgen")
        .arg(&wrapper_h)
        .args([
            "--use-core",
            "--ctypes-prefix",
            "core::ffi",
            "--no-layout-tests",
            "--allowlist-function",
            "libseat_.*",
            "--allowlist-type",
            "libseat.*",
            "--allowlist-var",
            "LIBSEAT_.*",
            "-o",
        ])
        .arg(&bindings_rs)
        .arg("--")
        .args(&cflag_list));
}

fn emit_link_flags(package: &str) {
    for flag in pkg_config(&["--libs", package]).split_whitespace() {
        if let Some(dir) = flag.strip_prefix("-L") {
            println!("cargo:rustc-link-search=native={dir}");
        } else if let Some(lib) = flag.strip_prefix("-l") {
            println!("cargo:rustc-link-lib={lib}");
        }
    }
}
