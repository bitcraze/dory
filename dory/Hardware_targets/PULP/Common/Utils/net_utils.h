#ifndef __PERF_UTILS_H__
#define __PERF_UTILS_H__
#include <stddef.h>
#include <stdint.h>

#define ASSERTION_FAILURE(...)                               \
    ({                                                       \
        printf("[ASSERT %s:%d] ", __FUNCTION__, __LINE__);   \
        printf(__VA_ARGS__);                                 \
        pmsis_exit(-1);                                      \
    })

typedef struct {
  unsigned int L3_input;
  unsigned int L3_output;
  unsigned int L3_after_weights;
  unsigned int L2_input;
  unsigned int bypass;
  unsigned int L2_output;
  unsigned int L2_weights;
  unsigned int L1_buffer;
  unsigned int ram;
  unsigned int out_mult;
  unsigned int out_shift;
  unsigned int layer_id;
} layer_args_t;

void print_perf(const char *name, const int cycles, const int macs);
void checksum(const char *name, const uint8_t *d, size_t size, uint32_t sum_true);
void checksumL3(const char *name, uint32_t L3_d, const uint8_t *L2_d, size_t size, uint32_t sum_true);
#endif
