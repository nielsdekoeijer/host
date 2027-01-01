pub struct PageBuffer {
    ptr: core::ptr::NonNull<u8>,
    len: usize,
}

impl PageBuffer {
    pub fn new(layout: core::alloc::Layout) -> Self {
        assert!(layout.size() > 0);
        assert!(layout.align() <= 4096);

        let ptr = unsafe {
            libc::mmap(
                core::ptr::null_mut(),
                layout.size(),
                libc::PROT_READ | libc::PROT_WRITE,
                libc::MAP_PRIVATE | libc::MAP_ANONYMOUS,
                -1,
                0,
            )
        };
        assert_ne!(ptr, libc::MAP_FAILED);

        Self {
            ptr: core::ptr::NonNull::new(ptr.cast::<u8>()).expect("mmap returned null"),
            len: layout.size(),
        }
    }

    pub fn as_mut_slice(&mut self) -> &mut [u8] {
        unsafe { core::slice::from_raw_parts_mut(self.ptr.as_ptr(), self.len) }
    }
}

impl Drop for PageBuffer {
    fn drop(&mut self) {
        unsafe {
            libc::munmap(self.ptr.as_ptr().cast(), self.len);
        }
    }
}

pub struct OwnedFd(libc::c_int);

impl OwnedFd {
    pub unsafe fn from_raw(fd: libc::c_int) -> Self {
        assert!(fd >= 0);
        Self(fd)
    }

    pub fn as_raw(&self) -> libc::c_int {
        self.0
    }
}

impl Drop for OwnedFd {
    fn drop(&mut self) {
        unsafe {
            libc::close(self.0);
        }
    }
}

pub struct MagicBuffer {
    ptr: core::ptr::NonNull<u8>,
    cap: usize,
}

impl MagicBuffer {
    pub fn new(cap: usize) -> Self {
        // assert page size, can be improved...
        assert!(cap > 0 && cap % 4096 == 0);

        // create file descriptor with drop guard
        let fd = unsafe { libc::memfd_create(c"magic_ring".as_ptr(), libc::MFD_CLOEXEC) };
        assert!(fd >= 0);
        let fd = OwnedFd(fd);

        // resize to specified size
        assert_eq!(unsafe { libc::ftruncate(fd.0, cap as libc::off_t) }, 0);

        // reserve 2 * cap contiguous virtual bytes
        let base = unsafe {
            libc::mmap(
                core::ptr::null_mut(),
                2 * cap,
                libc::PROT_NONE,
                libc::MAP_PRIVATE | libc::MAP_ANONYMOUS,
                -1,
                0,
            )
        };
        assert_ne!(base, libc::MAP_FAILED);

        // map the same memfd onto both halves back-to-back
        let b1 = unsafe { base.byte_add(0) };
        let p1 = unsafe {
            libc::mmap(
                b1,
                cap,
                libc::PROT_READ | libc::PROT_WRITE,
                libc::MAP_SHARED | libc::MAP_FIXED,
                fd.0,
                0,
            )
        };
        assert_eq!(p1, base);

        let b2 = unsafe { base.byte_add(cap) };
        let p2 = unsafe {
            libc::mmap(
                b2,
                cap,
                libc::PROT_READ | libc::PROT_WRITE,
                libc::MAP_SHARED | libc::MAP_FIXED,
                fd.0,
                0,
            )
        };
        assert_eq!(p2, b2);

        Self {
            ptr: core::ptr::NonNull::new(base.cast::<u8>()).expect("mmap returned null"),
            cap,
        }
    }

    pub fn cap(&self) -> usize {
        self.cap
    }

    pub fn slice_mut(&mut self, offset: usize, len: usize) -> &mut [u8] {
        assert!(offset < self.cap && len <= self.cap);
        unsafe { core::slice::from_raw_parts_mut(self.ptr.as_ptr().add(offset), len) }
    }

    pub fn slice(&self, offset: usize, len: usize) -> &[u8] {
        assert!(offset < self.cap && len <= self.cap);
        unsafe { core::slice::from_raw_parts(self.ptr.as_ptr().add(offset), len) }
    }
}

impl Drop for MagicBuffer {
    fn drop(&mut self) {
        unsafe {
            libc::munmap(self.ptr.as_ptr().cast(), 2 * self.cap);
        }
    }
}
