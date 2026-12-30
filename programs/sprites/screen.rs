// The functions of shared/sprites_draw.h.
use std::ptr::NonNull;

#[repr(C)]
struct RawScreen {
    _inside: [u8; 0],
}

#[repr(C)]
pub struct Rect {
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
    pub color: u32,
}

unsafe extern "C" {
    safe fn sprites_open(width: i32, height: i32) -> Option<NonNull<RawScreen>>;
    fn sprites_draw(screen: *mut RawScreen, rects: *const Rect, count: i64) -> u64;
    fn sprites_hash(screen: *const RawScreen) -> u32;
    fn sprites_close(screen: *mut RawScreen);
}

pub struct Screen(NonNull<RawScreen>);

impl Screen {
    pub fn open(width: i32, height: i32) -> Option<Self> {
        sprites_open(width, height).map(Screen)
    }
    pub fn draw(&mut self, rects: &[Rect]) -> u64 {
        // SAFETY: the screen is open, and C reads the elements of the slice during the call.
        unsafe { sprites_draw(self.0.as_ptr(), rects.as_ptr(), rects.len() as i64) }
    }
    pub fn hash(&self) -> u32 {
        // SAFETY: the screen is open.
        unsafe { sprites_hash(self.0.as_ptr()) }
    }
}

impl Drop for Screen {
    fn drop(&mut self) {
        // SAFETY: the screen is open, and nothing uses it after this.
        unsafe { sprites_close(self.0.as_ptr()) }
    }
}
