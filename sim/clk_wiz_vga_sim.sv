// Simulation-only stub for the Vivado Clocking Wizard (real IP is generated).
// DIV slows the pixel clock so the renderers are evaluated far fewer times and
// the end-to-end test finishes in seconds instead of hours. DIV = 1 matches the
// real 25 MHz pixel clock closely enough for timing-free logic.
`ifdef PIXDIV
localparam int PIXDIV = `PIXDIV;
`else
localparam int PIXDIV = 1;
`endif

module clk_wiz_vga #(
    parameter int DIV = PIXDIV
) (
    input  logic clk_in1,
    output logic clk_out1,
    input  logic reset,
    output logic locked
);
    logic [7:0] cnt = 8'd0;
    always_ff @(posedge clk_in1) cnt <= (cnt == DIV-1) ? 8'd0 : cnt + 8'd1;
    assign clk_out1 = (DIV == 1) ? clk_in1 : (cnt < DIV/2);
    assign locked   = 1'b1;
endmodule
