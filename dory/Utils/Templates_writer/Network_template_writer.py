# Network_template_writer.py
# Elia Cereda <elia.cereda@idsia.ch>
# Alessio Burrello <alessio.burrello@unibo.it>
# Thorir Mar Ingolfsson <thoriri@iis.ee.ethz.ch>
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

from mako.template import Template
from collections import OrderedDict
import math
import numpy as np
import os
from . import writer_utils as utils


def print_template_network(
    graph,
    HW_description,
    network_directory,
    config_file,
    verbose_level,
    perf_layer,
        app_directory,
        inc_dir_rel,
        src_dir_rel
):
    # Generate the Network management c file.
    tk = OrderedDict([])
    prefix = graph[0].prefix
    tk['prefix'] = prefix
    if 'Check' in verbose_level:
        tk['verbose'] = True
    else:
        tk['verbose'] = False
    weights_number = 0
    for nodes in graph:
        if 'FullyConnected' in nodes.name or 'Conv' in nodes.name:
            weights_number += 1
    tk['weights_number'] = weights_number
    tk['verbose_level'] = verbose_level
    tk['performance'] = perf_layer
    tk['l1_buffer'] = HW_description["memory"]["L1"]["dimension"] - HW_description["HW specific parameters"]["accelerator core0 stack"] - 7 * HW_description["HW specific parameters"]["accelerator core1-7 stack"]
    tk['master_stack'] = HW_description["HW specific parameters"]["accelerator core0 stack"] 
    tk['slave_stack'] = HW_description["HW specific parameters"]["accelerator core1-7 stack"]
    tk['l2_buffer_size'] = HW_description["memory"]["L2"]["dimension"] - config_file["code reserved space"] 
    MACs = 0
    flash_weigths_size = 0
    l3_activations_max_size = 0
    file_list_w = []
    list_h = []
    list_name = []
    for i, node in enumerate(graph):
        MACs += node.MACs

        # It's not clear to me why memory is multiplied 16x for layers with group > 1, this is introduced in Layer_node.py
        # On Flash they are definitely stored without 16x 
        if node.group == 1:
            flash_weight_size = node.weight_memory + node.constants_memory + node.bias_memory
        else:
            flash_weight_size = node.weight_memory/16 + node.constants_memory + node.bias_memory/16

        flash_weight_size = int(flash_weight_size + 3) // 4 * 4
        flash_weigths_size += flash_weight_size

        l2_tiling = node.tiling_dimensions["L2"]
        l3_tiling = node.tiling_dimensions["L3"]
        if l3_tiling["output_dimensions"] != l2_tiling["output_dimensions"]:
            # TODO: this wastes some memory, L3 inputs and outputs don't necessarily need to be stored simulateously
            l3_inputs_size = int(node.tiling_dimensions["L3"]["input_activation_memory"])
            l3_outputs_size = int(node.tiling_dimensions["L3"]["output_activation_memory"])
            l3_activations_max_size = max([l3_activations_max_size, l3_inputs_size, l3_outputs_size])

        if "Conv" in node.name or "FullyConnected" in node.name:
            file_list_w.append(node.prefixed_name+"_weights.hex")
        list_h.append(node.prefixed_name+".h")
        list_name.append(node.prefixed_name)
    tk['MACs'] = MACs
    tk['flash_weigths_size'] = flash_weigths_size
    tk['l3_input_size'] = l3_activations_max_size
    tk['l3_output_size'] = l3_activations_max_size
    tk['files_list'] = utils.print_file_list(file_list_w)
    tk['soc_voltage'] = HW_description["soc voltage"]
    tk['fc_frequency'] = HW_description["core frequency"]
    tk['cl_frequency'] = HW_description["accelerator frequency"]
    tk['sdk'] = HW_description["software development kit"]["name"]
    list_h = sorted(list(set(list_h)))
    tk['list_h'] = list_h
    tk['func_name'] = list_name
    tk['n_inputs'] = graph[0].n_test_inputs

    input_node = graph[0]
    tk['input_type'] = f"{input_node.input_activation_type}{input_node.input_activation_bits}_t"
    tk['input_count'] = input_node.input_channels * math.prod(input_node.input_dimensions)

    output_node = graph[-1]
    tk['output_type'] = f"{output_node.output_activation_type}{output_node.output_activation_bits}_t"
    tk['output_count'] = output_node.output_channels * math.prod(output_node.output_dimensions)

    try:
        output_dequant = np.loadtxt(os.path.join(network_directory, 'output_dequant.txt'), delimiter=',', dtype=np.float, usecols=[0])
        tk['output_dequant'] = output_dequant
    except FileNotFoundError:
        tk['output_dequant'] = None

    l = ""
    for k, v in tk.items():
        try:
            l += "// %s %d\n" % (k.ljust(30), v)
        except TypeError:
            try:
                l += "// %s %d\n" % (k.ljust(30), v[0])
            except (TypeError, IndexError):
                l += "// %s %s\n" % (k.ljust(30), v)
    tk['DORY_HW_graph'] = graph
    root = os.path.realpath(os.path.dirname(__file__))
    tmpl = Template(filename=os.path.join(root, "../../Hardware_targets", HW_description["name"], "Templates/network_c_template.c"))
    s = tmpl.render(verbose_log=l, **tk)
    save_string = os.path.join(app_directory, src_dir_rel, prefix + 'network.c')
    with open(save_string, "w") as f:
        f.write(s)

    tmpl = Template(filename=os.path.join(root, "../../Hardware_targets", HW_description["name"], "Templates/network_h_template.h"))
    s = tmpl.render(verbose_log=l, **tk)
    save_string = os.path.join(app_directory, inc_dir_rel, prefix + 'network.h')
    with open(save_string, "w") as f:
        f.write(s)

    tmpl = Template(filename=os.path.join(root, "../../Hardware_targets", HW_description["name"], "Templates/main_template.c"))
    s = tmpl.render(verbose_log=l, **tk)
    save_string = os.path.join(app_directory, 'example/main.c')
    os.makedirs(os.path.dirname(save_string), exist_ok=True)
    with open(save_string, "w") as f:
        f.write(s)

    tmpl = Template(filename=os.path.join(root, "../../Hardware_targets", HW_description["name"], "Templates/config_template.h"))
    s = tmpl.render(verbose_log=l, **tk)
    save_string = os.path.join(app_directory, 'example/config.h')
    os.makedirs(os.path.dirname(save_string), exist_ok=True)
    with open(save_string, "w") as f:
        f.write(s)
