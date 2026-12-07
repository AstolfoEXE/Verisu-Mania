// Read-only note-time list for one lane, with two synchronous read ports.
// Port A is used by the judge, port B by the note painter.
// DEMO = 1 reads the hand-written demo chart (chart_demo_pkg), DEMO = 0 reads
// the generated multi-song data (chart_data_pkg).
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
    function automatic logic [19:0] rd(input logic [ADDR_W-1:0] a);
        if (DEMO) return chart_demo_pkg::chart_time(LANE, int'(a[chart_demo_pkg::AW-1:0]));
        else      return lane_time(LANE, int'(a));
    endfunction

    always_ff @(posedge clk) begin
        data_a <= rd(addr_a);
        data_b <= rd(addr_b);
    end
endmodule
