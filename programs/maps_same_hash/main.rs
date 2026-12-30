mod hash;
#[path = "../maps/task.rs"]
mod task;

fn main() {
    task::run::<hash::ChosenHash>();
}
