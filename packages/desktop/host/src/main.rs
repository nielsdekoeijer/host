fn main() -> std::process::ExitCode {
    let boot = app::BootConfig {
        backend_kind: if std::env::var_os("WAYLAND_DISPLAY").is_some() {
            app::typesystem::WaylandBackendKind::Nested
        } else {
            app::typesystem::WaylandBackendKind::Direct
        },
    };

    let mut buffer = util::PageBuffer::new(app::required_memory());
    let mut arena = util::Arena::new(buffer.as_mut_slice());
    let mut stdout = util::OutputStream::stdout(16 << 10);
    let mut stderr = util::OutputStream::stderr(16 << 10);
    let mut ring = io_uring::IoUring::new(256).expect("failed to create io_uring ring");

    match app::run(boot, &mut arena, &mut ring, &mut stdout, &mut stderr) {
        Ok(()) => std::process::ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("application failed: {error:?}");
            std::process::ExitCode::FAILURE
        }
    }
}
