// Read-only note-time list for one lane, with two synchronous read ports.
// Port A is used by the judge. Port B is reserved for the note painter (phase 2b).
module chart_rom
    import chart_demo_pkg::*;
#(
    parameter int LANE = 0
) (
    input  logic          clk,
    input  logic [AW-1:0] addr_a,
    output logic [19:0]   data_a,
    input  logic [AW-1:0] addr_b,
    output logic [19:0]   data_b
);
    always_ff @(posedge clk) begin
        data_a <= chart_time(LANE, int'(addr_a));
        data_b <= chart_time(LANE, int'(addr_b));
    end
endmodule
