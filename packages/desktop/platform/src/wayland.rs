#[allow(
    non_camel_case_types,
    non_snake_case,
    non_upper_case_globals,
    dead_code,
    clippy::all
)]
pub mod sys {
    include!(concat!(env!("OUT_DIR"), "/wayland.rs"));
}

#[derive(Debug)]
pub enum WaylandError {
    Connect,
    Roundtrip,
}

pub struct WaylandDisplay {
    inner: core::ptr::NonNull<sys::wl_display>,
}

impl WaylandDisplay {
    pub fn new() -> Result<Self, WaylandError> {
        let inner = core::ptr::NonNull::new(unsafe {
            sys::wl_display_connect(core::ptr::null())
        })
        .ok_or(WaylandError::Connect)?;

        Ok(Self { inner })
    }

    pub fn roundtrip(&self) -> Result<(), WaylandError> {
        let status = unsafe { sys::wl_display_roundtrip(self.inner.as_ptr()) };

        if status < 0 {
            Err(WaylandError::Roundtrip)
        } else {
            Ok(())
        }
    }
}

impl Drop for WaylandDisplay {
    fn drop(&mut self) {
        unsafe {
            sys::wl_display_disconnect(self.inner.as_ptr());
        }
    }
}

