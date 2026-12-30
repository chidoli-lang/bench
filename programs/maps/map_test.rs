mod hash;
#[allow(dead_code)]
mod task;
mod test_map;

fn main() {
    test_map::test_map::<hash::ChosenHash>();
}
