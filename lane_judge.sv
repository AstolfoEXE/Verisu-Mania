module lane_judge #(
    parameter int PERFECT_MS      = 40,
    parameter int GOOD_MS         = 100,
    parameter int INPUT_OFFSET_MS = 0     // later: calibration setting
) (
    input  logic               clk,
    input  logic               rst,
    input  logic signed [31:0] song_time_ms,

    input  logic               note_valid,    // a pending note exists
    input  logic signed [31:0] note_time_ms,  // its target time
    input  logic               press,         // lane_press pulse

    output logic               judge_valid,   // one-clock pulse
    output logic [1:0]         judge,         // 1 = Perfect, 2 = Good, 3 = Miss
    output logic signed [15:0] error_ms       // positive = late
);
    localparam logic [1:0] J_PERFECT = 2'd1;
    localparam logic [1:0] J_GOOD    = 2'd2;
    localparam logic [1:0] J_MISS    = 2'd3;

    logic signed [31:0] err, abs_err, last_note;
    logic               resolved;

    always_comb begin
        err     = song_time_ms - note_time_ms - INPUT_OFFSET_MS;
        abs_err = (err < 0) ? -err : err;
    end

    always_ff @(posedge clk) begin
        judge_valid <= 1'b0;
        last_note   <= note_time_ms;

        if (rst || !note_valid || note_time_ms != last_note) begin
            resolved <= 1'b0;                 // a new or absent note: re-arm
        end else if (!resolved) begin
            if (err > GOOD_MS) begin          // deadline passed: automatic miss
                judge_valid <= 1'b1;
                judge       <= J_MISS;
                error_ms    <= err[15:0];
                resolved    <= 1'b1;
            end else if (press && abs_err <= GOOD_MS) begin
                judge_valid <= 1'b1;
                judge       <= (abs_err <= PERFECT_MS) ? J_PERFECT : J_GOOD;
                error_ms    <= err[15:0];
                resolved    <= 1'b1;
            end
        end
    end
endmodule