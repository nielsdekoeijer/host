#![no_std]

pub mod typesystem;
mod vk;
mod wayland;

use crate::typesystem::IOEvent;

/// Immutable startup settings
pub struct BootConfig {
    pub backend_kind: crate::typesystem::WaylandBackendKind,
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
) -> Result<(), platform::wayland::WaylandError> {
    assert!(arena.remaining() >= required_memory().size());

    let mut backend = wayland::WaylandBackend::new(&boot.backend_kind, arena, stderr)?;

    backend.register(ring);

    let entry = ash::Entry::linked();
    let instance = vk::Instance::new(&entry, &boot.backend_kind, stderr);

    let signal_fd = util::SignalFd::termination();
    signal_fd.arm(ring).expect("io_uring sq full");

    // Program loop
    'main: loop {
        stdout.flush(ring).expect("io_uring sq full");
        stderr.flush(ring).expect("io_uring sq full");

        ring.submit_and_wait(1).expect("io_uring submit_and_wait");

        for cqe in ring.completion() {
            match IOEvent::from_tag(cqe.user_data()) {
                Some(IOEvent::Seat) => backend.handle_completion_seat(stderr),
                Some(IOEvent::Stdout) => stdout.complete(cqe.result()),
                Some(IOEvent::Stderr) => stderr.complete(cqe.result()),
                Some(IOEvent::Signal) => {
                    if let Some(signal) = signal_fd.read() {
                        writeln!(stderr, "caught signal '{signal}'");
                        break 'main;
                    }
                }

                None => {}
            }
        }
    }

    writeln!(stderr, "exited gracefully");

    Ok(())
}
