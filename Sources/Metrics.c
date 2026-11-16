#include "Metrics.h"
#include <libproc.h>
#include <string.h>
#include <sys/resource.h>

int guard_metrics(int32_t root, GuardMetric *output, int capacity) {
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
        output[written++] = (GuardMetric){queue[i], info.ri_proc_start_abstime,
            info.ri_user_time + info.ri_system_time, info.ri_phys_footprint,
            strstr(path, "(Renderer)") != NULL};
    }
    return written;
}
