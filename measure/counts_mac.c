// Prints what the Mac counts for each processor since it was started, as /proc/stat has it on Linux: one line for all
// and one for each, with the hundredths of a second as user, at low priority, in the system and idle.
#include <mach/mach.h>
#include <stdint.h>
#include <stdio.h>

static void line(const uint64_t t[CPU_STATE_MAX]) {
    printf(" %llu %llu %llu %llu 0 0 0 0\n", (unsigned long long)t[CPU_STATE_USER], (unsigned long long)t[CPU_STATE_NICE],
           (unsigned long long)t[CPU_STATE_SYSTEM], (unsigned long long)t[CPU_STATE_IDLE]);
}

int main(void) {
    natural_t processors;
    mach_msg_type_number_t count;
    processor_cpu_load_info_t load;
    kern_return_t error = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &processors, (processor_info_array_t *)&load, &count);
    if (error || !processors || count != processors * PROCESSOR_CPU_LOAD_INFO_COUNT) {
        fprintf(stderr, "counts: %s\n", mach_error_string(error));
        return 1;
    }
    uint64_t all[CPU_STATE_MAX] = {0};
    for (natural_t p = 0; p < processors; p++) {
        for (int i = 0; i < CPU_STATE_MAX; i++) all[i] += load[p].cpu_ticks[i];
    }
    printf("cpu");
    line(all);
    for (natural_t p = 0; p < processors; p++) {
        uint64_t own[CPU_STATE_MAX];
        for (int i = 0; i < CPU_STATE_MAX; i++) own[i] = load[p].cpu_ticks[i];
        printf("cpu%u", p);
        line(own);
    }
    return fflush(stdout) || ferror(stdout) ? 1 : 0;
}
