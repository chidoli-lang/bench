mod hash;
#[allow(dead_code)]
#[path = "../maps/task.rs"]
mod task;
#[path = "../maps/test_map.rs"]
mod test_map;

fn main() {
    test_map::test_map::<hash::ChosenHash>();
}
