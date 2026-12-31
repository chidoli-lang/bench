//! A pool with room for a fixed number of objects. An object keeps its place until it
//! is removed. The version of a place grows with each object put there and with each
//! one removed, so it is odd while an object is there, and the handle of a removed
//! object finds nothing, whoever has the place now.

// Counted as: pools and maps
#[derive(Clone, Copy, Default)]
pub struct Handle {
    place: u32,
    version: u32,
}

/// No place: no pool has so much room.
const NONE: u32 = u32::MAX;

struct Slot<T> {
    object: T,
    version: u32,
    next_free: u32,
}

pub struct Pool<T> {
    slots: Vec<Slot<T>>,
    room: usize,
    free: u32,
}

impl<T: Copy> Pool<T> {
    pub fn with_room(room: u32) -> Self {
        let room = room as usize;
        Pool {
            slots: Vec::with_capacity(room),
            room,
            free: NONE,
        }
    }

    pub fn insert(&mut self, object: T) -> Handle {
        if self.free != NONE {
            let place = self.free;
            let slot = &mut self.slots[place as usize];
            self.free = slot.next_free;
            slot.object = object;
            slot.version += 1;
            return Handle {
                place,
                version: slot.version,
            };
        }
        // Counted as: checks
        assert!(self.slots.len() < self.room, "the pool is full");
        // Counted as: pools and maps
        let place = self.slots.len() as u32;
        self.slots.push(Slot {
            object,
            version: 1,
            next_free: NONE,
        });
        Handle { place, version: 1 }
    }

    fn slot(&mut self, h: Handle) -> Option<&mut Slot<T>> {
        self.slots
            .get_mut(h.place as usize)
            .filter(|slot| slot.version == h.version)
    }

    /// `None` if the object was removed.
    pub fn get(&mut self, h: Handle) -> Option<&T> {
        self.slot(h).map(|slot| &slot.object)
    }

    /// `None` if the object was removed before.
    pub fn remove(&mut self, h: Handle) -> Option<T> {
        let free = self.free;
        let slot = self.slot(h)?;
        slot.version += 1;
        slot.next_free = free;
        let object = slot.object;
        self.free = h.place;
        Some(object)
    }

    pub fn iter_mut(&mut self) -> impl Iterator<Item = &mut T> {
        self.slots
            .iter_mut()
            .filter(|slot| slot.version % 2 == 1)
            .map(|slot| &mut slot.object)
    }
}
