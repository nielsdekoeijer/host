fn main() {
    let boot = app::BootConfig {
        nested: std::env::var_os("WAYLAND_DISPLAY").is_some(),
    };

    let mut buffer = util::PageBuffer::new(app::required_memory());
    let mut arena = util::Arena::new(buffer.as_mut_slice());
    let mut stdout = util::OutputStream::stdout(16 << 10);
    let mut stderr = util::OutputStream::stderr(16 << 10);
    let mut ring = io_uring::IoUring::new(256).expect("failed to create io_uring ring");

    app::run(boot, &mut arena, &mut ring, &mut stdout, &mut stderr);
}
