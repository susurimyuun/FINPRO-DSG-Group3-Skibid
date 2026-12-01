## ============================================================================
## Digilent Zybo Z7-10 Constraints Skeleton (xc7z010clg400-1)
## Reference: Digilent official Zybo-Z7-Master.xdc (DO NOT use non-Z7 Zybo XDC)
## IMPORTANT: Keep exact port names below so top_gpu.vhd & top_gate1_test.vhd match!
## ============================================================================

## TODO 1: Board Clock Signal (125.000 MHz -> Pin K17, LVCMOS33, 8.00 ns period)
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { sysclk }];
# create_clock -name sys_clk_pin -period <PERIOD_NS> -waveform {0 4} [get_ports { sysclk }];

## TODO 2: Slide Switches (sw[0]..sw[3], LVCMOS33)
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { sw[0] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { sw[1] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { sw[2] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { sw[3] }];

## TODO 3: Push Buttons (btn[0]..btn[3], LVCMOS33)
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { btn[0] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { btn[1] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { btn[2] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { btn[3] }];

## TODO 4: On-Board LEDs (led[0]..led[3], LVCMOS33)
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { led[0] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { led[1] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { led[2] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD LVCMOS33 } [get_ports { led[3] }];

## TODO 5: HDMI TX Differential Pairs (IOSTANDARD TMDS_33 — use HDMI TX, NOT HDMI RX!)
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_clk_n }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_clk_p }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_n[0] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_p[0] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_n[1] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_p[1] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_n[2] }];
# set_property -dict { PACKAGE_PIN <PIN> IOSTANDARD TMDS_33 } [get_ports { hdmi_tx_p[2] }];

## TODO 6 (Optional Timing Hygiene): Add false paths on async switches/buttons/LEDs
# set_false_path -from [get_ports { btn[*] sw[*] }]
# set_false_path -to   [get_ports { led[*] }]
