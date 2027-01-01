// Wayland backend implementation.

use crate::typesystem::WaylandBackendKind;

pub struct DirectWaylandBackend<'buf> {
    seat_handle: platform::seat::SeatHandle<'buf>,
}

impl<'buf> DirectWaylandBackend<'buf> {
    pub fn new(
        arena: &mut util::Arena<'buf>,
        stderr: &mut util::OutputStream,
    ) -> Self {
        let backend = Self {
            seat_handle: platform::seat::SeatHandle::new(arena).expect("failed to create seat"),
        };
        writeln!(stderr, "direct backend created ok");
        backend
    }

    pub fn register(
        self: &Self,
        ring: &mut io_uring::IoUring,
    ) {
        // register seat callback
        let sqe = io_uring::opcode::PollAdd::new(
            io_uring::types::Fd(self.seat_handle.fd().expect("failed to get seat fd")),
            libc::POLLIN as u32,
        )
        .multi(true)
        .build()
        .user_data(crate::typesystem::TAG_SEAT);

        unsafe { ring.submission().push(&sqe) }.expect("io_uring sq full");
    }
}

pub struct NestedWaylandBackend {
    parent: platform::wayland::WaylandDisplay,
}

impl NestedWaylandBackend {
    pub fn new(stderr: &mut util::OutputStream) -> Result<Self, platform::wayland::WaylandError> {
        let parent = platform::wayland::WaylandDisplay::new()?;
        parent.roundtrip()?;

        writeln!(stderr, "nested backend connected and roundtrip succeeded");
        Ok(Self { parent })
    }
}

pub enum WaylandBackend<'buf> {
    Direct(DirectWaylandBackend<'buf>),
    Nested(NestedWaylandBackend),
}

impl<'buf> WaylandBackend<'buf> {
    pub fn new(
        kind: &WaylandBackendKind,
        arena: &mut util::Arena<'buf>,
        stderr: &mut util::OutputStream,
    ) -> Result<Self, platform::wayland::WaylandError> {
        match kind {
            WaylandBackendKind::Direct => {
                let backend = DirectWaylandBackend::new(arena, stderr);
                Ok(Self::Direct(backend))
            }
            WaylandBackendKind::Nested => {
                let backend = NestedWaylandBackend::new(stderr)?;
                Ok(Self::Nested(backend))
            }
            WaylandBackendKind::Headless => {
                unimplemented!("headless backend")
            }
        }
    }

    pub fn register(
        &self,
        ring: &mut io_uring::IoUring,
    ) {
        match self {
            Self::Direct(backend) => backend.register(ring),
            Self::Nested(_) => {}
        }
    }

    pub fn handle_completion_seat(
        &mut self,
        stderr: &mut util::OutputStream,
    ) {
        if let Self::Direct(backend) = self {
            backend
                .seat_handle
                .dispatch()
                .expect("seat dispatch failed");

            if backend.seat_handle.is_enabled() {
                backend
                    .seat_handle
                    .open_device(c"/dev/dri/card1")
                    .expect("failed to open seat device");
            }

            writeln!(stderr, "handled seat completion");
        }
    }
}
