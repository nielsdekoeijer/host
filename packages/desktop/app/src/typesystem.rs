pub enum WaylandBackendKind {
    Nested,
    Direct,
    Headless,
}

pub const TAG_SEAT: u64 = 1;

/// Enum of all io_uring events
#[repr(u64)]
pub enum IOEvent {
    Seat = TAG_SEAT,
    Stdout = util::io::TAG_STDOUT,
    Stderr = util::io::TAG_STDERR,
    Signal = util::io::TAG_SIGNAL,
}

impl IOEvent {
    pub fn from_tag(tag: u64) -> Option<Self> {
        match tag {
            TAG_SEAT => Some(IOEvent::Seat),
            util::io::TAG_STDOUT => Some(Self::Stdout),
            util::io::TAG_STDERR => Some(Self::Stderr),
            util::io::TAG_SIGNAL => Some(Self::Signal),
            _ => None,
        }
    }
}
