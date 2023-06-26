#include "net_utils.h"

#include "mem.h"

#include <stdio.h>

#define MIN(x, y)           \
  ({                        \
    __typeof__(x) _x = (x); \
    __typeof__(y) _y = (y); \
    _x < _y ? _x : _y;      \
  })

void print_perf(const char *name, const int cycles, const int macs) {
  float perf = (float) macs / cycles;
  printf("\n%s performance:\n", name);
  printf("  - num cycles: %d\n", cycles);
  printf("  - MACs: %d\n", macs );
  printf("  - MAC/cycle: %g\n", perf);
  printf("  - n. of Cores: %d\n\n", NUM_CORES);
}

void checksum(const char *name, const uint8_t *d, size_t size, uint32_t sum_true) {
  uint32_t sum = 0;
  for (int i = 0; i < size; i++) sum += d[i];

  printf("Checking %s: Checksum ", name);
  if (sum_true == sum)
    printf("OK\n");
  else
    printf("Failed: true [%u] vs. calculated [%u]\n", sum_true, sum);
}

void checksumL3(const char *name, uint32_t L3_d, const uint8_t *L2_d, size_t size, uint32_t sum_true) {
  uint32_t sum = 0;

  size_t remaining_size = size;
  while (remaining_size > 0) {
    size_t batch_size = MIN(remaining_size, 128);
    cl_ram_read(L2_d, L3_d, batch_size);
    for (int i = 0; i < batch_size; i++) sum += L2_d[i];
    L3_d += batch_size;
    remaining_size -= batch_size;
  }

  printf("Checking %s: Checksum ", name);
  if (sum_true == sum)
    printf("OK\n");
  else
    printf("Failed: true [%u] vs. calculated [%u]\n", sum_true, sum);
}
