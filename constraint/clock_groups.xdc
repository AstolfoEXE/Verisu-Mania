## The 100 MHz game clock and the pixel clock only exchange data through
## snapshot_cdc and the lane_pix synchronizer, so Vivado should not time paths
## between them. Without this, those crossings are timed as if the clocks were
## in step and report large violations that cannot happen in hardware.
## Add this file to the constraints of the project next to the master XDC.
set_clock_groups -asynchronous \
    -group [get_clocks sys_clk_pin] \
    -group [get_clocks clk_out1_clk_wiz_vga]
