`timescale 1ns / 1ps

// Multi-song chart test (chart_engine with MULTI = 1) on the sample
// chart_data_pkg: slot 0 is the 12-note sample chart, slots 1..8 are the
// 22-note demo chart stored after it. Checks that every lane stops at its own
// last note and never reads into the neighboring chart.
module tb_chart_multi;
    import pulse4_pkg::*;
    import chart_data_pkg::*;

    localparam int S = 8;

    logic clk = 0, rst = 1, restart = 0;
    logic signed [31:0] t = 0;
    logic [3:0] press = 4'b0000;
    logic [4*ADDR_W-1:0] song_base  = '0;
    logic [4*ADDR_W-1:0] song_count = '0;

    logic               judge_valid;
    logic [1:0]         judge;
    logic signed [15:0] error_ms;
    logic [4*S-1:0]     slot_valid;
    logic [4*S*11-1:0]  slot_y;

    chart_engine #(.S(S), .MULTI(1'b1)) dut (
        .clk(clk), .rst(rst), .restart(restart),
        .song_time_ms(t), .speed_level(SPEED_DEFAULT),
        .press(press),
        .song_base(song_base), .song_count(song_count),
        .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms),
        .slot_valid(slot_valid), .slot_y(slot_y)
    );

    always #5 clk = ~clk;

    int n_perfect = 0, n_good = 0, n_miss = 0, errors = 0;

    always @(posedge clk) begin
        if (judge_valid) begin
            case (judge)
                2'd1:    n_perfect++;
                2'd2:    n_good++;
                2'd3:    n_miss++;
                default: ;
            endcase
        end
    end

    function automatic int exp_y(input int dt);
        int spd, prod;
        spd  = ((HIT_C + NOTE_H/2) * 65536 + approach_ms(SPEED_DEFAULT)/2) / approach_ms(SPEED_DEFAULT);
        prod = dt * spd;
        return HIT_C - (prod >>> 16);
    endfunction

    function automatic int n_vis(input int lane);
        int c;
        c = 0;
        for (int k = 0; k < S; k++)
            if (slot_valid[S*lane + k]) c++;
        return c;
    endfunction

    function automatic int y_of(input int lane, input int k);
        logic signed [10:0] y;
        y = slot_y[11*(S*lane + k) +: 11];
        return int'(y);
    endfunction

    task automatic check_int(input string name, input int got, input int expected);
        if (got != expected) begin
            errors++;
            $display("FAIL %s: got %0d, expected %0d", name, got, expected);
        end
    endtask

    // Choose a chart the way the top level will, then start it
    task automatic start_slot(input int slot);
        for (int l = 0; l < 4; l++) begin
            song_base [ADDR_W*l +: ADDR_W] = ADDR_W'(chart_base(slot, l));
            song_count[ADDR_W*l +: ADDR_W] = ADDR_W'(chart_count(slot, l));
        end
        n_perfect = 0; n_good = 0; n_miss = 0;
        t = 0; press = 4'b0000;
        @(posedge clk); #1; restart = 1;
        @(posedge clk); #1; restart = 0;
        repeat (200) @(posedge clk); #1;
    endtask

    task automatic goto_ms(input int ms);
        t = ms;
        repeat (200) @(posedge clk); #1;
    endtask

    // Play the whole chart of a slot: press each selected note at (time + offset)
    task automatic autoplay(
        input string      name,
        input int         slot,
        input int         offset,
        input logic [3:0] mask,
        input int         exp_p,
        input int         exp_g,
        input int         exp_m
    );
        start_slot(slot);

        for (int ms = 0; ms <= 11000; ms++) begin
            t = ms;
            for (int l = 0; l < 4; l++) begin
                press[l] = 1'b0;
                for (int i = 0; i < chart_count(slot, l); i++) begin
                    if (mask[l] &&
                        int'(lane_time(l, chart_base(slot, l) + i)) + offset == ms)
                        press[l] = 1'b1;
                end
            end
            @(posedge clk); #1;
            press = 4'b0000;
            repeat (2) @(posedge clk); #1;
        end
        repeat (200) @(posedge clk); #1;

        check_int({name, ": perfect"}, n_perfect, exp_p);
        check_int({name, ": good"},    n_good,    exp_g);
        check_int({name, ": miss"},    n_miss,    exp_m);
        check_int({name, ": notes left on screen"},
                  n_vis(0) + n_vis(1) + n_vis(2) + n_vis(3), 0);
    endtask

    initial begin
        repeat (5) @(posedge clk); #1;
        rst = 0;
        repeat (5) @(posedge clk); #1;

        // The sample chart has 3 notes per lane, none of the demo notes
        autoplay("sample exact",        0, 0, 4'b1111, 12, 0,  0);
        autoplay("sample no presses",   0, 0, 4'b0000,  0, 0, 12);
        autoplay("sample lane 1 only",  0, 0, 4'b0010,  3, 0,  9);
        // Charts stored after it
        autoplay("demo slot 1 exact",   1, 0, 4'b1111, 22, 0,  0);
        autoplay("demo slot 8 exact",   8, 0, 4'b1111, 22, 0,  0);

        // The painter must not show demo notes while the sample chart plays
        start_slot(0);
        goto_ms(1000);
        check_int("slot 0 t=1000 lane 0 count", n_vis(0), 1);
        check_int("slot 0 t=1000 lane 1 count", n_vis(1), 1);
        check_int("slot 0 t=1000 lane 2 count", n_vis(2), 0);
        check_int("slot 0 t=1000 lane 3 count", n_vis(3), 0);
        check_int("slot 0 t=1000 lane 0 y", y_of(0, 0), exp_y(2113 - 1000));
        check_int("slot 0 t=1000 lane 1 y", y_of(1, 0), exp_y(2624 - 1000));

        if (errors == 0) $display("PASS: chart_multi");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end

    initial begin
        #4_000_000_000;
        $display("FAIL: watchdog timeout");
        $finish;
    end
endmodule
