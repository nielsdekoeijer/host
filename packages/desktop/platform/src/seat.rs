#[allow(
    non_camel_case_types,
    non_snake_case,
    non_upper_case_globals,
    dead_code,
    clippy::all
)]
pub mod sys {
    include!(concat!(env!("OUT_DIR"), "/libseat.rs"));
}

#[derive(Debug)]
pub enum SeatError {
    Open,
    OpenDevice,
    GetFd,
    Dispatch,
}

struct SeatData {
    enabled: core::sync::atomic::AtomicBool,
}

unsafe extern "C" fn on_enable(
    seat: *mut sys::libseat,
    userdata: *mut core::ffi::c_void,
) {
    let data = unsafe { &*(userdata as *const SeatData) };

    data.enabled
        .store(true, core::sync::atomic::Ordering::Release);
}

unsafe extern "C" fn on_disable(
    seat: *mut sys::libseat,
    userdata: *mut core::ffi::c_void,
) {
    let data = unsafe { &*(userdata as *const SeatData) };

    data.enabled
        .store(false, core::sync::atomic::Ordering::Release);

    unsafe {
        sys::libseat_disable_seat(seat);
    }
}

struct SeatSharedState {
    listener: sys::libseat_seat_listener,
    userdata: SeatData,

    // prevent this type for implementing `Unpin`
    pin: core::marker::PhantomPinned,
}

impl SeatSharedState {
    pub fn new() -> Self {
        Self {
            listener: sys::libseat_seat_listener {
                enable_seat: Some(on_enable),
                disable_seat: Some(on_disable),
            },

            userdata: SeatData {
                enabled: core::sync::atomic::AtomicBool::new(false),
            },

            pin: core::marker::PhantomPinned,
        }
    }
}

pub struct SeatDevice {
    id: libc::c_int,
    fd: util::OwnedFd,
}

impl SeatDevice {
    fn new(
        id: libc::c_int,
        fd: util::OwnedFd,
    ) -> Self {
        Self { id, fd }
    }

    pub fn fd(&self) -> libc::c_int {
        self.fd.as_raw()
    }
}

pub struct SeatHandle<'buf> {
    inner: core::pin::Pin<&'buf mut SeatSharedState>,
    handle: core::ptr::NonNull<sys::libseat>,
    device: Option<SeatDevice>,
}

impl<'buf> SeatHandle<'buf> {
    pub fn new(arena: &mut util::Arena<'buf>) -> Result<Self, SeatError> {
        let inner = arena
            .alloc::<SeatSharedState>()
            .ok_or(SeatError::Open)?
            .write(SeatSharedState::new());

        let inner = unsafe { core::pin::Pin::new_unchecked(inner) };

        let handle = core::ptr::NonNull::new(unsafe {
            sys::libseat_open_seat(
                &inner.listener as *const _,
                &inner.userdata as *const _ as *mut core::ffi::c_void,
            )
        })
        .ok_or(SeatError::Open)?;

        Ok(Self {
            inner,
            handle,
            device: None,
        })
    }

    pub fn fd(&self) -> Result<libc::c_int, SeatError> {
        let fd = unsafe { sys::libseat_get_fd(self.handle.as_ptr()) };

        if fd < 0 {
            return Err(SeatError::GetFd);
        }

        Ok(fd)
    }

    pub fn dispatch(&self) -> Result<(), SeatError> {
        let err = unsafe { sys::libseat_dispatch(self.handle.as_ptr(), 0) };

        if err < 0 {
            return Err(SeatError::Dispatch);
        }

        Ok(())
    }

    pub fn is_enabled(&self) -> bool {
        self.inner
            .userdata
            .enabled
            .load(core::sync::atomic::Ordering::Acquire)
    }

    pub fn open_device(
        &mut self,
        path: &core::ffi::CStr,
    ) -> Result<(), SeatError> {
        if !self.is_enabled() {
            return Err(SeatError::OpenDevice);
        }

        self.close_device();

        let mut fd = -1;
        let id = unsafe { sys::libseat_open_device(self.handle.as_ptr(), path.as_ptr(), &mut fd) };

        if id < 0 {
            return Err(SeatError::OpenDevice);
        }

        // SAFETY: successful libseat_open_device transferred this fd to us.
        let fd = unsafe { util::OwnedFd::from_raw(fd) };
        self.device = Some(SeatDevice::new(id, fd));

        Ok(())
    }

    pub fn device(&self) -> Option<&SeatDevice> {
        self.device.as_ref()
    }

    pub fn close_device(&mut self) {
        if let Some(device) = self.device.take() {
            unsafe {
                sys::libseat_close_device(self.handle.as_ptr(), device.id);
            }
        }
    }
}

impl Drop for SeatHandle<'_> {
    fn drop(&mut self) {
        self.close_device();

        unsafe {
            sys::libseat_close_seat(self.handle.as_ptr());
        }
    }
}
