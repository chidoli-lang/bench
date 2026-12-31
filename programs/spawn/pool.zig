//! A pool with room for a fixed number of objects. An object keeps its place until it
//! is removed. The version of a place grows with each object put there and with each
//! one removed, so it is odd while an object is there, and the handle of a removed
//! object finds nothing, whoever has the place now.

// Counted as: pools and maps
const std = @import("std");

pub const Handle = struct { place: u32, version: u32 };

/// No place: no pool has so much room.
const none = std.math.maxInt(u32);

pub fn Pool(comptime T: type) type {
    return struct {
        const Self = @This();
        const Slot = struct { object: T, version: u32, next_free: u32 };

        slots: std.ArrayList(Slot),
        free: u32 = none,

        pub fn initRoom(gpa: std.mem.Allocator, room: u32) !Self {
            return .{ .slots = try .initCapacity(gpa, room) };
        }

        pub fn deinit(self: *Self, gpa: std.mem.Allocator) void {
            self.slots.deinit(gpa);
        }

        pub fn insert(self: *Self, object: T) error{PoolFull}!Handle {
            if (self.free != none) {
                const place = self.free;
                const slot = &self.slots.items[place];
                self.free = slot.next_free;
                slot.object = object;
                slot.version += 1;
                return .{ .place = place, .version = slot.version };
            }
            const place = self.slots.items.len;
            self.slots.appendBounded(.{ .object = object, .version = 1, .next_free = none }) catch return error.PoolFull;
            return .{ .place = @intCast(place), .version = 1 };
        }

        /// null if the object was removed.
        pub fn get(self: *Self, h: Handle) ?*T {
            if (h.place >= self.slots.items.len) return null;
            const slot = &self.slots.items[h.place];
            return if (slot.version == h.version) &slot.object else null;
        }

        /// null if the object was removed before.
        pub fn remove(self: *Self, h: Handle) ?T {
            const object = self.get(h) orelse return null;
            const removed = object.*;
            const slot = &self.slots.items[h.place];
            slot.version += 1;
            slot.next_free = self.free;
            self.free = h.place;
            return removed;
        }

        pub const Iterator = struct {
            slots: []Slot,
            place: usize = 0,

            pub fn next(self: *Iterator) ?*T {
                while (self.place < self.slots.len) {
                    const slot = &self.slots[self.place];
                    self.place += 1;
                    if (slot.version % 2 == 1) return &slot.object;
                }
                return null;
            }
        };

        pub fn iterator(self: *Self) Iterator {
            return .{ .slots = self.slots.items };
        }
    };
}
