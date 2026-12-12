#include "Metrics.h"
#include <libproc.h>
#include <mach/mach_time.h>
#include <string.h>
#include <sys/resource.h>

int guard_metrics(int32_t root, GuardMetric *output, int capacity) {
    mach_timebase_info_data_t timebase;
    if (mach_timebase_info(&timebase) != KERN_SUCCESS || !timebase.denom) return -1;
    int32_t queue[256] = {root};
    int count = 1, written = 0;
    char rootpath[PROC_PIDPATHINFO_MAXSIZE];
    if (proc_pidpath(root, rootpath, sizeof(rootpath)) <= 0) return -1;
    char *bundle = strstr(rootpath, ".app/");
    size_t prefix = bundle ? (size_t)(bundle - rootpath) + 5 : strlen(rootpath);
    for (int i = 0; i < count && written < capacity; i++) {
        int32_t children[256];
        int child_count = proc_listchildpids(queue[i], children, sizeof(children));
        if (child_count > 0) for (int j = 0; j < child_count && j < 256 && count < 256; j++) {
            int seen = 0;
            for (int k = 0; k < count; k++) if (queue[k] == children[j]) seen = 1;
            if (!seen) queue[count++] = children[j];
        }
        char path[PROC_PIDPATHINFO_MAXSIZE];
        if (proc_pidpath(queue[i], path, sizeof(path)) <= 0 || strncmp(path, rootpath, prefix)) continue;
        struct rusage_info_v2 info = {0};
        if (proc_pid_rusage(queue[i], RUSAGE_INFO_V2, (rusage_info_t *)&info) != 0) return -1;
        // libproc reports CPU time in Mach ticks. Widen before scaling long-lived processes.
        __uint128_t ticks = (__uint128_t)info.ri_user_time + info.ri_system_time;
        uint64_t cpu_ns = (uint64_t)(ticks * timebase.numer / timebase.denom);
        output[written++] = (GuardMetric){queue[i], info.ri_proc_start_abstime,
            cpu_ns, info.ri_phys_footprint,
            strstr(path, "(Renderer)") != NULL};
    }
    return written;
}
