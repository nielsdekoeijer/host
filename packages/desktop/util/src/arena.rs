pub struct Arena<'buf> {
    buf: &'buf mut [u8],
}

impl<'buf> Arena<'buf> {
    pub fn new(buf: &'buf mut [u8]) -> Self {
        Self { buf }
    }

    pub fn bytes(self: &mut Self, layout: core::alloc::Layout) -> Option<&'buf mut [u8]> {
        let pad = self.buf.as_ptr().align_offset(layout.align());
        let len = pad.checked_add(layout.size())?;

        if len > self.buf.len() {
            return None;
        }

        // Take ownership of local buffer
        let buf = core::mem::take(&mut self.buf);

        // Split dropping the padding
        let (_, r) = buf.split_at_mut(pad);

        // Split the allocated bits
        let (l, r) = r.split_at_mut(layout.size());

        self.buf = r;
        Some(l)
    }

    pub fn alloc<T>(self: &mut Self) -> Option<&'buf mut core::mem::MaybeUninit<T>> {
        const { assert!(!core::mem::needs_drop::<T>()) }
        let bytes = self.bytes(core::alloc::Layout::new::<T>())?;
        let ptr = bytes.as_mut_ptr().cast::<core::mem::MaybeUninit<T>>();
        Some(unsafe { &mut *ptr })
    }

    pub fn scope<T>(self: &mut Self, f: impl FnOnce(&mut Arena<'_>) -> T) -> T {
        let mut sub = Arena::new(self.buf);
        f(&mut sub)
    }

    pub fn remaining(&self) -> usize {
        self.buf.len()
    }
}
