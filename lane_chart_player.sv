// Walks one lane's note list and judges one note at a time.
// The pointer advances after every judgment (hit or miss).
// PW is the pointer width: the demo chart needs AW bits, multi-song charts more.
module lane_chart_player
    import chart_demo_pkg::*;
#(
    parameter int PW = AW
) (
    input  logic               clk,
    input  logic               rst,
    input  logic               restart,        // one-clock pulse: back to first note
    input  logic signed [31:0] song_time_ms,
    input  logic               press,          // lane_press pulse

    output logic [PW-1:0]      rom_addr,
    input  logic [19:0]        rom_data,       // valid one clock after rom_addr

    output logic               judge_valid,
    output logic [1:0]         judge,          // 1 = Perfect, 2 = Good, 3 = Miss
    output logic signed [15:0] error_ms,
    output logic [PW-1:0]      cur_idx         // index of the note being judged
);
    logic [PW-1:0] ptr = '0;
    wire           note_valid = (rom_data != CHART_END);

    lane_judge u_judge (
        .clk(clk), .rst(rst),
        .song_time_ms(song_time_ms),
        .note_valid(note_valid),
        .note_time_ms({12'd0, rom_data}),
        .press(press),
        .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms)
    );

    assign rom_addr = ptr;
    assign cur_idx  = ptr;     // still the judged note while judge_valid is high

    always_ff @(posedge clk) begin
        if (rst || restart)  ptr <= '0;
        else if (judge_valid) ptr <= ptr + 1'b1;
    end
endmodule
