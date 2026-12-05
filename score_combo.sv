// Score, combo and per-judgment counters.
// Runs in the 100 MHz domain and consumes one event per judge_valid pulse.
//
// Scoring (documented in the report):
//   Perfect 300 points, Good 100 points, Miss 0 points.
//   Combo increments on Perfect and Good, resets on Miss.
//   Accuracy = (300*P + 100*G) / (300*(P+G+M)).
module score_combo (
    input  logic        clk,
    input  logic        rst,
    input  logic        clear,        // pulse: start of a new song

    input  logic        judge_valid,  // one-clock pulse from lane_judge
    input  logic [1:0]  judge,        // 1 = Perfect, 2 = Good, 3 = Miss

    output logic [23:0] score,
    output logic [13:0] combo,
    output logic [13:0] max_combo,
    output logic [13:0] cnt_p,
    output logic [13:0] cnt_g,
    output logic [13:0] cnt_m,
    output logic [31:0] acc_num,      // 300*P + 100*G
    output logic [31:0] acc_den       // 300*(P+G+M)
);
    localparam logic [1:0] J_PERFECT = 2'd1;
    localparam logic [1:0] J_GOOD    = 2'd2;
    localparam logic [1:0] J_MISS    = 2'd3;

    wire [13:0] combo_next = combo + 14'd1;

    always_ff @(posedge clk) begin
        if (rst || clear) begin
            score     <= 24'd0;
            combo     <= 14'd0;
            max_combo <= 14'd0;
            cnt_p     <= 14'd0;
            cnt_g     <= 14'd0;
            cnt_m     <= 14'd0;
            acc_num   <= 32'd0;
            acc_den   <= 32'd0;
        end else if (judge_valid) begin
            acc_den <= acc_den + 32'd300;

            case (judge)
                J_PERFECT: begin
                    score     <= score + 24'd300;
                    cnt_p     <= cnt_p + 14'd1;
                    acc_num   <= acc_num + 32'd300;
                    combo     <= combo_next;
                    max_combo <= (combo_next > max_combo) ? combo_next : max_combo;
                end
                J_GOOD: begin
                    score     <= score + 24'd100;
                    cnt_g     <= cnt_g + 14'd1;
                    acc_num   <= acc_num + 32'd100;
                    combo     <= combo_next;
                    max_combo <= (combo_next > max_combo) ? combo_next : max_combo;
                end
                J_MISS: begin
                    cnt_m <= cnt_m + 14'd1;
                    combo <= 14'd0;
                end
                default: ;
            endcase
        end
    end
endmodule
