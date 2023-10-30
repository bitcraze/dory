# network.mk
# Elia Cereda <elia.cereda@idsia.ch>
# Alessio Burrello <alessio.burrello@unibo.it>
#
# Copyright (C) 2022-2023 IDSIA, USI-SUPSI
#               2019-2020 University of Bologna
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

CORE ?= 1
FLASH_TYPE ?= HYPERFLASH
RAM_TYPE ?= HYPERRAM

APP_SRCS += $(wildcard $(${network_dir_var})/src/*.c)
APP_CFLAGS += -I$(${network_dir_var})/inc
APP_LDFLAGS += -lm

APP_CFLAGS += -DNUM_CORES=$(CORE)

# -O2 with -fno-indirect-inlining is just as fast as -O3 and reduces code size considerably
# by not inlining of small functions in the management code
APP_CFLAGS  += -O2 -fno-indirect-inlining -flto
APP_LDFLAGS += -Wl,--print-memory-usage -flto

% if sdk == 'pulp-sdk':
APP_CFLAGS += -DPULP_SDK=1

CONFIG_HYPERRAM = 1
CONFIG_HYPERFLASH = 1
% elif sdk == 'gap_sdk':
APP_CFLAGS += -DGAP_SDK=1
% endif

ifeq '$(FLASH_TYPE)' 'MRAM'
    READFS_FLASH = target/chip/soc/mram
endif

APP_CFLAGS += -DFLASH_TYPE=$(FLASH_TYPE) -DUSE_$(FLASH_TYPE) -DUSE_$(RAM_TYPE)
% if blocking_dma:
APP_CFLAGS += -DALWAYS_BLOCK_DMA_TRANSFERS
% endif
% if single_core_dma:
APP_CFLAGS += -DSINGLE_CORE_DMA
% endif

% if do_flash:
% for layer in layers_w:
${flash_files_var} += $(${network_dir_var})/hex/${layer}
% endfor
% if n_inputs > 1:
% for n_in in range(n_inputs):
${flash_files_var} += $(${network_dir_var})/hex/${prefix}inputs_${n_in}.hex
% endfor
% else:
${flash_files_var} += $(${network_dir_var})/hex/${prefix}inputs.hex
% endif

READFS_FILES += $(${flash_files_var})
% endif
% if sdk == 'gap_sdk':
APP_CFLAGS += -DFS_READ_FS
% endif
#PLPBRIDGE_FLAGS += -f
