// Read-only note-time list for one lane, with two synchronous read ports.
// Port A is used by the judge, port B by the note painter.
// DEMO = 1 reads the hand-written demo chart (chart_demo_pkg), DEMO = 0 reads
// the generated multi-song data (chart_data_pkg).
//
// The list is copied into a memory at start-up (the initial block below runs
// when the design is built, not in hardware), so the hardware only has a
// plain registered memory read and Vivado can put it in block RAM. Reading the
// package functions directly in hardware made a long chain of logic that did
// not meet 100 MHz. ram_style (not rom_style) is used because Vivado follows
// it reliably for a memory that is filled in an initial block and has two
// read ports; with rom_style one lane was built from logic instead of block RAM.
module chart_rom
    import chart_data_pkg::*;
#(
    parameter int LANE = 0,
    parameter bit DEMO = 1'b1
) (
    input  logic              clk,
    input  logic [ADDR_W-1:0] addr_a,
    output logic [19:0]       data_a,
    input  logic [ADDR_W-1:0] addr_b,
    output logic [19:0]       data_b
);
    (* ram_style = "block" *) logic [19:0] mem [0:(1 << ADDR_W) - 1];

    if (DEMO) begin : g_demo
        initial begin
            for (int i = 0; i < (1 << ADDR_W); i++)
                mem[i] = chart_demo_pkg::chart_time(LANE, i % (1 << chart_demo_pkg::AW));
        end
    end else begin : g_chart
        initial begin
            for (int i = 0; i < (1 << ADDR_W); i++)
                mem[i] = lane_time(LANE, i);
        end
    end

    always_ff @(posedge clk) begin
        data_a <= mem[addr_a];
        data_b <= mem[addr_b];
    end
endmodule
