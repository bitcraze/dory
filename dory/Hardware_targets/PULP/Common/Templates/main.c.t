/*
 * main.c
 * Elia Cereda <elia.cereda@idsia.ch>
 * Alessio Burrello <alessio.burrello@unibo.it>
 *
 * Copyright (C) 2022-2023 IDSIA, USI-SUPSI
 *               2019-2020 University of Bologna
 * 
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
<%
l3_supported = DORY_HW_graph[0].HW_description['memory']['levels'] > 2
n_inputs = DORY_HW_graph[0].n_test_inputs
single_input = n_inputs==1
%>\
% if not l3_supported:
#include "${prefix}input.h"
% else:
#include "mem.h"
% endif
#include "${prefix}network.h"

#include "pmsis.h"

% if verbose:
#define VERBOSE 1
% endif

% if sdk == 'pulp-sdk':
unsigned int PMU_set_voltage(unsigned int Voltage, unsigned int CheckFrequencies) {
  return 0;
}
% endif

void cluster_init(pi_device_t *cluster) {
    struct pi_cluster_conf cluster_conf;

    pi_cluster_conf_init(&cluster_conf);
    cluster_conf.id=0;
    
    pi_open_from_conf(cluster, &cluster_conf);

    int32_t status = pi_cluster_open(cluster);
    printf("Cluster init:\t%s\n", status ? "Failed" : "OK");

    if (status) {
        pmsis_exit(status);
    }
}

int main () {
  PMU_set_voltage(${soc_voltage}, 0);
  pi_time_wait_us(10000);
  pi_freq_set(PI_FREQ_DOMAIN_FC, ${fc_frequency});
  pi_time_wait_us(10000);
  pi_freq_set(PI_FREQ_DOMAIN_CL, ${cl_frequency});
  pi_time_wait_us(10000);
  printf(
    "SOC configuration:\t\tVDD %.1fV, FC %.1fMHz, CL %.1fMHz\n",
    ${soc_voltage / 1e3}, ${fc_frequency / 1e6}, ${cl_frequency / 1e6}
  );

% if sdk == 'pulp-sdk':
  #if __PLATFORM__ == ARCHI_PLATFORM_FPGA
    *(int*)(ICACHE_PREFETCH) = 0xFFFF;
  #endif
% endif
  
  pi_device_t cluster;
  pi_task_t network_done;

  cluster_init(&cluster);

/*
    Opening of Filesystem and Ram
*/
% if l3_supported:
  mem_init();
% endif
  ${prefix}network_init();
    
  size_t l2_buffer_size = ${prefix.upper()}NETWORK_L2_BUFFER_SIZE;
  void *l2_buffer = pi_l2_malloc(l2_buffer_size);
  printf("Network:\t\t\t%s, %dB @ L2, 0x%08x\n", l2_buffer?"OK":"Failed", l2_buffer_size, l2_buffer);
  if (!l2_buffer) {
      pmsis_exit(-1);
  }

  /*
    Allocating space for input
  */
  void *l2_input = pi_l2_malloc(${prefix.upper()}NETWORK_INPUT_SIZE);
#ifdef VERBOSE
  printf("\nL2 input alloc initial\t@ 0x%08x:\t%s\n", (unsigned int)l2_input, l2_input?"Ok":"Failed");
#endif
  size_t input_size = 1000000;
% if l3_supported:

  void *ram_input = ram_malloc(input_size);
% endif
% if not single_input:
  for (int exec = 0; exec < ${n_inputs}; exec++) {
    % if l3_supported:
      load_file_to_ram(ram_input, ${prefix}Input_names[exec]);
    % endif
% elif l3_supported:
      load_file_to_ram(ram_input, "${prefix}inputs.hex");
% endif
% if l3_supported:
      ram_read(l2_input, ram_input, ${prefix.upper()}NETWORK_INPUT_SIZE);
% endif
      ${prefix}network_run_async(l2_input, l2_input, l2_buffer, l2_buffer_size, ${"0" if single_input else "exec"}, &cluster, /* input_done */ NULL, pi_task_block(&network_done));
      pi_task_wait_on(&network_done);
% if not single_input:
  }
% endif

% if l3_supported:
  ram_free(ram_input, input_size);
% endif
  pi_l2_free(l2_input, ${prefix.upper()}NETWORK_INPUT_SIZE);
  ${prefix}network_terminate();
}
