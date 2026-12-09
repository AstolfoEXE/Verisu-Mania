// Chart playback for all four lanes: ROM, player + judge, and painter per lane,
// plus the serializer that merges their judgments into one event stream.
// Everything runs in the 100 MHz domain.
//
// MULTI = 0 plays the hand-written demo chart (song_base / song_count unused).
// MULTI = 1 plays the chart found at song_base / song_count in chart_data_pkg;
// lane l uses bits [ADDR_W*l +: ADDR_W] of both buses. Keep them stable while
// a song is running and give chart_base() / chart_count() of the selected
// slot (song * 3 + difficulty).
module chart_engine
    import chart_data_pkg::*;
#(
    parameter int S     = 8,                  // on-screen note slots per lane
    parameter bit MULTI = 1'b0
) (
    input  logic               clk,
    input  logic               rst,
    input  logic               restart,       // one-clock pulse: song start
    input  logic signed [31:0] song_time_ms,
    input  logic [4:0]         speed_level,
    input  logic [3:0]         press,         // lane press pulses (already gated)

    input  logic [4*ADDR_W-1:0] song_base,    // first address of the chart, per lane
    input  logic [4*ADDR_W-1:0] song_count,   // notes of the chart, per lane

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
        logic [ADDR_W-1:0] base_l, count_l;
        logic [ADDR_W-1:0] pptr, addr_a, addr_b, idx;
        logic [19:0]       data_a, data_b, pdata, pdata_q;
        logic              ok_q;

        assign base_l  = MULTI ? song_base[ADDR_W*l +: ADDR_W]  : '0;
        assign count_l = MULTI ? song_count[ADDR_W*l +: ADDR_W] : ADDR_W'(chart_demo_pkg::MAXN);

        chart_rom #(.LANE(l), .DEMO(!MULTI)) rom (
            .clk(clk),
            .addr_a(addr_a), .data_a(data_a),
            .addr_b(addr_b), .data_b(data_b)
        );

        // The player sees the end marker once it has passed the last note of
        // this chart, so it never reads into the next chart.
        assign addr_a = base_l + pptr;
        always_ff @(posedge clk) ok_q <= (pptr < count_l);
        assign pdata = ok_q ? data_a : chart_demo_pkg::CHART_END;

        // The block RAM output is registered once more before it reaches the
        // judge. The RAM clock-to-output delay plus the judge's subtract and
        // compare chain did not fit in one 100 MHz clock. The note time now
        // reaches the judge one clock later; the judge only re-arms for the
        // next note, so this does not change any result.
        always_ff @(posedge clk) pdata_q <= pdata;

        lane_chart_player #(.PW(ADDR_W)) player (
            .clk(clk), .rst(rst), .restart(restart),
            .song_time_ms(song_time_ms),
            .press(press[l]),
            .rom_addr(pptr), .rom_data(pdata_q),
            .judge_valid(jv[l]),
            .judge(jj[2*l +: 2]),
            .error_ms(je[16*l +: 16]),
            .cur_idx(idx)
        );

        lane_painter #(.S(S), .PW(ADDR_W)) painter (
            .clk(clk), .rst(rst), .restart(restart),
            .song_time_ms(song_time_ms),
            .speed_level(speed_level),
            .base(base_l), .count(count_l),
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
