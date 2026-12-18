# example constraints targeting an OG Zybo with a 100mbps LAN8720 breakout board
# wired up through jumper cables (see showcase video)
# regular ports wired up to JB ports 1-12, but the LAN8720 50 MHz oscillator is connected to
# pin 7 on JD7 

# Original Zybo - external LAN8720 PHY

# REFCLK -> JD7: 50 MHz clock INPUT
set_property -dict {PACKAGE_PIN U14 IOSTANDARD LVCMOS33} \
    [get_ports clk]
create_clock -name rmii_clk -period 20.000 [get_ports clk]

# TX0 -> JB1
set_property -dict {PACKAGE_PIN T20 IOSTANDARD LVCMOS33} \
    [get_ports {bits_out[0]}]

# TX1 -> JB2
set_property -dict {PACKAGE_PIN U20 IOSTANDARD LVCMOS33} \
    [get_ports {bits_out[1]}]

# TX_EN -> JB3
set_property -dict {PACKAGE_PIN V20 IOSTANDARD LVCMOS33} \
    [get_ports tx_enable]

# BTN0 -> active-high reset
set_property -dict {PACKAGE_PIN R18 IOSTANDARD LVCMOS33} \
    [get_ports reset]

# SW0 high enables periodic transmission
set_property -dict {PACKAGE_PIN G15 IOSTANDARD LVCMOS33} [get_ports tx_run]

# SW0, RMII heartbeat, run enabled, TX activity
set_property -dict {PACKAGE_PIN M14 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN M15 IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN G14 IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN D18 IOSTANDARD LVCMOS33} [get_ports {led[3]}]
