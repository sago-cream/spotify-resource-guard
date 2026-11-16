#include <stdint.h>
typedef struct {
    int32_t pid;
    uint64_t birth;
    uint64_t cpu_ns;
    uint64_t footprint;
    int32_t renderer;
} GuardMetric;
int guard_metrics(int32_t root, GuardMetric *output, int capacity);
