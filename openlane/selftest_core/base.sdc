set_units -time ns

create_clock -name CLK -period 25 [get_ports CLK]

set_input_delay 2.5 -clock CLK [remove_from_collection [all_inputs] [get_ports CLK]]
set_output_delay 2.5 -clock CLK [all_outputs]
