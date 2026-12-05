// Four lanes of chart ROM + player + judge.
module judge_bank
    import chart_demo_pkg::*;
(
    input  logic               clk,
    input  logic               rst,
    input  logic               restart,
    input  logic signed [31:0] song_time_ms,
    input  logic [3:0]         press,

    output logic [3:0]         judge_valid,
    output logic [7:0]         judge,       // 2 bits per lane
    output logic [63:0]        error_ms     // 16 bits per lane, signed, positive = late
);
    for (genvar l = 0; l < 4; l++) begin : g_lane
        logic [AW-1:0] addr;
        logic [19:0]   data;

        chart_rom #(.LANE(l)) rom (
            .clk(clk),
            .addr_a(addr), .data_a(data),
            .addr_b('0),   .data_b()
        );

        lane_chart_player player (
            .clk(clk), .rst(rst), .restart(restart),
            .song_time_ms(song_time_ms),
            .press(press[l]),
            .rom_addr(addr), .rom_data(data),
            .judge_valid(judge_valid[l]),
            .judge(judge[2*l +: 2]),
            .error_ms(error_ms[16*l +: 16])
        );
    end
endmodule
