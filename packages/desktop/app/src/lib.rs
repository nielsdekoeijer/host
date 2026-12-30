#![no_std]

mod vk;

/// Immutable startup settings
pub struct BootConfig {
    pub nested: bool,
}

/// Live OS/GPU platform handles
pub struct PlatformConfig {}

/// Hot-reloadable application logic
pub struct AppConfig {}

/// Get the memory layout required for the application
pub fn required_memory() -> core::alloc::Layout {
    core::alloc::Layout::from_size_align(1 << 16, 4096).unwrap()
}

/// Runs the application
pub fn run<'a>(
    boot: BootConfig,
    arena: &mut util::Arena<'a>,
    ring: &mut io_uring::IoUring,
    stdout: &mut util::OutputStream,
    stderr: &mut util::OutputStream,
) {
    assert!(arena.remaining() >= required_memory().size());

    let signal_fd = util::SignalFd::termination();
    signal_fd.arm(ring).expect("io_uring sq full");

    // vulkan
    let entry = ash::Entry::linked();
    let instance = vk::Instance::new(&entry, boot.nested);

    writeln!(stderr, "vulkan created ok");

    // Program loop
    'main: loop {
        stdout.flush(ring).expect("io_uring sq full");
        stderr.flush(ring).expect("io_uring sq full");

        ring.submit_and_wait(1).expect("io_uring submit_and_wait");

        for cqe in ring.completion() {
            match cqe.user_data() {
                util::io::TAG_STDOUT => stdout.complete(cqe.result()),
                util::io::TAG_STDERR => stderr.complete(cqe.result()),
                util::io::TAG_SIGNAL => {
                    if let Some(signal) = signal_fd.read() {
                        writeln!(stderr, "caught signal '{signal}'");
                        break 'main;
                    }
                }
                _ => {}
            }
        }
    }

    writeln!(stderr, "exited gracefully");
}
