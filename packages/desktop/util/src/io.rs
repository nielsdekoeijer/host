pub const TAG_STDOUT: u64 = u64::MAX - 0;
pub const TAG_STDERR: u64 = u64::MAX - 1;
pub const TAG_SIGNAL: u64 = u64::MAX - 2;

pub struct BufferedStream {
    buf: crate::MagicBuffer,

    read: usize,

    len: usize,

    /// Amount of bytes dropped due to not having enough space.
    dropped: usize,
}

impl BufferedStream {
    pub fn new(buf: crate::MagicBuffer) -> Self {
        Self {
            buf,
            read: 0,
            len: 0,
            dropped: 0,
        }
    }

    pub fn push(&mut self, data: &[u8]) {
        if data.is_empty() {
            return;
        }

        if data.len() > self.buf.cap() - self.len {
            self.dropped += data.len();
            return;
        }

        let write = (self.read + self.len) % self.buf.cap();
        self.buf.slice_mut(write, data.len()).copy_from_slice(data);
        self.len += data.len();
    }

    pub fn as_slice(&self) -> &[u8] {
        self.buf.slice(self.read, self.len)
    }

    pub fn consume(&mut self, n: usize) {
        let n = n.min(self.len);
        self.read = (self.read + n) % self.buf.cap();
        self.len -= n;
        if self.len == 0 {
            self.read = 0;
        }
    }

    pub fn dropped(&self) -> usize {
        self.dropped
    }
}

impl core::fmt::Write for BufferedStream {
    fn write_str(&mut self, s: &str) -> core::fmt::Result {
        self.push(s.as_bytes());
        Ok(())
    }
}


pub struct OutputStream {
    buf: BufferedStream,

    fd: libc::c_int,

    tag: u64,

    in_flight: bool,
}

impl OutputStream {
    pub fn new(fd: libc::c_int, tag: u64, cap: usize) -> Self {
        Self {
            fd,
            tag,
            buf: BufferedStream::new(crate::MagicBuffer::new(cap)),
            in_flight: false,
        }
    }

    pub fn stdout(cap: usize) -> Self {
        Self::new(libc::STDOUT_FILENO, TAG_STDOUT, cap)
    }

    pub fn stderr(cap: usize) -> Self {
        Self::new(libc::STDERR_FILENO, TAG_STDERR, cap)
    }

    pub fn push(&mut self, data: &[u8]) {
        self.buf.push(data);
    }

    pub fn write_fmt(&mut self, args: core::fmt::Arguments<'_>) {
        let _ = core::fmt::Write::write_fmt(self, args);
    }

    pub fn in_flight(&self) -> bool {
        self.in_flight
    }

    pub fn flush(
        &mut self,
        ring: &mut io_uring::IoUring,
    ) -> Result<(), io_uring::squeue::PushError> {
        if self.in_flight {
            return Ok(());
        }

        let bytes = self.buf.as_slice();
        if bytes.is_empty() {
            return Ok(());
        }

        let sqe = io_uring::opcode::Write::new(
            io_uring::types::Fd(self.fd),
            bytes.as_ptr(),
            bytes.len() as u32,
        )
        .offset(u64::MAX)
        .build()
        .user_data(self.tag);

        unsafe { ring.submission().push(&sqe)? };
        self.in_flight = true;
        Ok(())
    }

    pub fn complete(&mut self, res: i32) {
        self.in_flight = false;

        if res > 0 {
            self.buf.consume(res as usize);
        }
    }

    pub fn drain_sync(&mut self) {
        loop {
            let bytes = self.buf.as_slice();
            if bytes.is_empty() {
                break;
            }

            let written = unsafe { libc::write(self.fd, bytes.as_ptr().cast(), bytes.len()) };
            if written <= 0 {
                break;
            }

            self.buf.consume(written as usize);
        }
    }
}

impl core::fmt::Write for OutputStream {
    fn write_str(&mut self, s: &str) -> core::fmt::Result {
        self.buf.write_str(s)
    }
}

impl Drop for OutputStream {
    fn drop(&mut self) {
        self.drain_sync();
    }
}


pub struct SignalFd {
    fd: libc::c_int,
}

impl SignalFd {
    pub fn new(signals: &[libc::c_int]) -> Self {
        let mut mask: libc::sigset_t = unsafe { core::mem::zeroed() };
        unsafe { libc::sigemptyset(&raw mut mask) };
        for &sig in signals {
            unsafe { libc::sigaddset(&raw mut mask, sig) };
        }
        assert_eq!(
            unsafe { libc::sigprocmask(libc::SIG_BLOCK, &raw const mask, core::ptr::null_mut()) },
            0
        );

        let fd =
            unsafe { libc::signalfd(-1, &raw const mask, libc::SFD_NONBLOCK | libc::SFD_CLOEXEC) };
        assert!(fd >= 0);

        Self { fd }
    }

    pub fn termination() -> Self {
        Self::new(&[libc::SIGINT, libc::SIGTERM])
    }

    pub fn arm(&self, ring: &mut io_uring::IoUring) -> Result<(), io_uring::squeue::PushError> {
        let sqe = io_uring::opcode::PollAdd::new(io_uring::types::Fd(self.fd), libc::POLLIN as u32)
            .multi(true)
            .build()
            .user_data(TAG_SIGNAL);

        unsafe { ring.submission().push(&sqe) }
    }

    pub fn read(&self) -> Option<libc::c_int> {
        let mut info: libc::signalfd_siginfo = unsafe { core::mem::zeroed() };
        let size = core::mem::size_of::<libc::signalfd_siginfo>();
        let n = unsafe { libc::read(self.fd, (&raw mut info).cast(), size) };
        (n == size as isize).then_some(info.ssi_signo as libc::c_int)
    }
}

impl Drop for SignalFd {
    fn drop(&mut self) {
        unsafe {
            libc::close(self.fd);
        }
    }
}
