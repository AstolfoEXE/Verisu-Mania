// Chart playback for all four lanes: ROM, player + judge, and painter per lane,
// plus the serializer that merges their judgments into one event stream.
// Everything runs in the 100 MHz domain.
module chart_engine
    import chart_demo_pkg::*;
#(
    parameter int S = 8                       // on-screen note slots per lane
) (
    input  logic               clk,
    input  logic               rst,
    input  logic               restart,       // one-clock pulse: song start
    input  logic signed [31:0] song_time_ms,
    input  logic [2:0]         speed_level,
    input  logic [3:0]         press,         // lane press pulses (already gated)

    output logic               judge_valid,   // serialized, one event per clock
    output logic [1:0]         judge,
    output logic signed [15:0] error_ms,

    output logic [4*S-1:0]     slot_valid,    // lane l uses bits [S*l +: S]
    output logic [4*S*11-1:0]  slot_y         // lane l uses bits [11*S*l +: 11*S]
);
    logic [3:0]  jv;
    logic [7:0]  jj;
    logic [63:0] je;

    for (genvar l = 0; l < 4; l++) begin : g_lane
        logic [AW-1:0] addr_a, addr_b, idx;
        logic [19:0]   data_a, data_b;

        chart_rom #(.LANE(l)) rom (
            .clk(clk),
            .addr_a(addr_a), .data_a(data_a),
            .addr_b(addr_b), .data_b(data_b)
        );

        lane_chart_player player (
            .clk(clk), .rst(rst), .restart(restart),
            .song_time_ms(song_time_ms),
            .press(press[l]),
            .rom_addr(addr_a), .rom_data(data_a),
            .judge_valid(jv[l]),
            .judge(jj[2*l +: 2]),
            .error_ms(je[16*l +: 16]),
            .cur_idx(idx)
        );

        lane_painter #(.S(S)) painter (
            .clk(clk), .rst(rst), .restart(restart),
            .song_time_ms(song_time_ms),
            .speed_level(speed_level),
            .hit(jv[l] && (jj[2*l +: 2] != 2'd3)),
            .hit_idx(idx),
            .rom_addr(addr_b), .rom_data(data_b),
            .slot_valid(slot_valid[S*l +: S]),
            .slot_y(slot_y[11*S*l +: 11*S])
        );
    end

    judge_serializer ser (
        .clk(clk), .rst(rst),
        .jv(jv), .j(jj), .err(je),
        .o_valid(judge_valid), .o_judge(judge), .o_err(error_ms)
    );
endmodule
