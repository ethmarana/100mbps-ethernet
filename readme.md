# Low-Latency Ethernet MAC Transmitter

A SystemVerilog transmit datapath for 100 Mb/s Ethernet over RMII. It accepts frame bytes over a ready/valid interface, adds the Ethernet preamble, start-of-frame delimiter, and CRC-32 frame check sequence (FCS), then serializes each byte into 2-bit RMII transfers.

The `CUT_THROUGH` parameter selects store-and-forward (`0`) or cut-through (`1`) at build time. In cut-through mode, `START_THRESHOLD` sets how many bytes must be buffered before transmission can begin.

In Vivado XSim, cut-through reduced TX start latency from **121.10 µs to 60 ns** for a 1,514-byte input frame with a one-byte start threshold.

## Hardware Demo

Demo on a Zybo with an external LAN8720 RMII PHY handwired, sniffing packets with Wireshark on the host (click thumbnail for youtube demo).

[![Watch the Ethernet TX demo](https://i.ytimg.com/vi/3PkY-F2_sNk/hqdefault.jpg)](https://youtu.be/3PkY-F2_sNk?si=FeAXSEnPDgTtpT5O)

## Datapath

<p align="center">
  <img src="TX/TX_Diagram.svg" alt="Ethernet TX datapath" width="400">
</p>

[`txtop.sv`](TX/txtop.sv) connects the input FIFO, TX controller, CRC-32 generator, and RMII serializer.

## Why Cut-Through?

**Store-and-forward** buffers the entire frame before transmitting. That adds a wait that grows with frame size, but once transmission starts, a stall at the input can't starve the transmitter because the whole frame is already buffered.

**Cut-through** starts sending while the rest of the frame is still arriving. This reduces start latency, but the FIFO can underrun if the source stalls too long or supplies bytes slower than the transmitter consumes them. Raising `START_THRESHOLD` gives the transmitter more buffered data to absorb short stalls, at the cost of a later start. It can't compensate for a source that's consistently too slow.

The one-byte threshold in this test measures the low-latency case with a steady, line-rate source. It isn't a guarantee that the same threshold works with a bursty source.

## Verification

The [self-checking testbench](TX/txtop_tb.sv) sends two 1,514-byte frames per run and checks the transmitted bytes, FCS, continuous transmit enable within each frame, and interframe gap. Each input frame contains a 14-byte header and a 1,500-byte payload. The source supplies one byte every four cycles at 50 MHz. TX start latency is measured from the first accepted input byte to the first sampled 2-bit RMII preamble transfer.

| Configuration | Simulated TX start latency | Idle cycles between frames |
| --- | ---: | ---: |
| Store-and-forward | 6,055 cycles (121.10 µs) | 51 |
| Cut-through (1-byte threshold) | 3 cycles (60 ns) | 51 |

### Run the Simulation in Vivado

1. Add these files under **Design Sources**:
   - `TX/txtop.sv`
   - `TX/TXbuffer/txbuffer.sv`
   - `TX/TXbuffer/syncfifo.sv`
   - `TX/TX Control/ctrl.sv`
   - `TX/CRC/crc32.sv`
   - `TX/RMII Serializer/rmii.sv`
2. Add `TX/txtop_tb.sv` under **Simulation Sources** and set `txtop_tb` as the simulation top.
3. Set `CUT_THROUGH = 0` in the testbench, launch **Run Behavioral Simulation**, and enter `run all` in the Tcl Console.
4. Set `CUT_THROUGH = 1`, leave `START_THRESHOLD(1)` in the DUT instance, and rerun. Both runs should print `pass: both frames, fcs values, and interframe gap`.

## FPGA Implementation

To run this transmitter on hardware, use an **RMII PHY wired to FPGA fabric I/O** so the programmable logic (PL) can drive `TXD[1:0]` and `TX_EN` and use the 50 MHz RMII reference clock. If the onboard PHY is wired only to a Zynq processing system (PS) Ethernet controller, use an external RMII PHY connected to the PL.

The Vivado implementation run for these results targeted the **Arty A7-100T**.

| Metric | Result |
| --- | ---: |
| Internal clock constraint | 50 MHz |
| Post-route setup slack | +13.486 ns |
| LUTs | 150 |
| Slice registers | 117 |
| Block RAM tiles | 1 |