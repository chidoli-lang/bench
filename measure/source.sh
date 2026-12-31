#!/bin/sh
# Prints the file in which the number of rule 5 stands: measure/source.sh WORKLOAD NAME
case $1/$2 in
maps/cpp_*) echo programs/maps/task.hpp ;;
maps*/rust-*) echo programs/maps/task.rs ;;
maps*/zig-*) echo programs/maps/task.zig ;;
maps_same_hash/cpp_*) echo programs/maps/task.hpp ;;
orders_*/chidoli_*) echo programs/orders/play.chi ;;
*)
    w=$1
    case $w in orders_*) w=orders ;; esac
    case $2 in c_*) e=c ;; cpp_*) e=cpp ;; rust-*) e=rs ;; zig-*) e=zig ;; odin-*) e=odin ;; chidoli_*) e=chi ;; *) exit 1 ;; esac
    echo "programs/$w/main.$e"
    ;;
esac
