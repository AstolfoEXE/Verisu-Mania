// Turns up to four simultaneous judge events (one per lane) into a stream of
// one event per clock, so a single score_combo can count all of them.
// An event is delayed by at most three clocks.
module judge_serializer (
    input  logic        clk,
    input  logic        rst,

    input  logic [3:0]  jv,      // judge_valid per lane
    input  logic [7:0]  j,       // 2-bit judge per lane
    input  logic [63:0] err,     // 16-bit error per lane

    output logic        o_valid,
    output logic [1:0]  o_judge,
    output logic signed [15:0] o_err
);
    logic [3:0]  pend = 4'b0000;
    logic [1:0]  st_j [0:3];
    logic [15:0] st_e [0:3];

    logic [3:0]  eff;
    int          sel;

    always_comb begin
        eff = pend | jv;
        sel = 0;
        for (int l = 3; l >= 0; l--)
            if (eff[l]) sel = l;           // lowest pending lane wins
    end

    always_ff @(posedge clk) begin
        o_valid <= 1'b0;

        if (rst) begin
            pend <= 4'b0000;
        end else begin
            for (int l = 0; l < 4; l++) begin
                if (jv[l]) begin
                    st_j[l] <= j[2*l +: 2];
                    st_e[l] <= err[16*l +: 16];
                end
            end

            if (|eff) begin
                o_valid <= 1'b1;
                o_judge <= jv[sel] ? j[2*sel +: 2]    : st_j[sel];
                o_err   <= jv[sel] ? err[16*sel +: 16] : st_e[sel];
                pend    <= eff & ~(4'b0001 << sel);
            end else begin
                pend    <= 4'b0000;
            end
        end
    end
endmodule
