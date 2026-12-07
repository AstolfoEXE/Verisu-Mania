`timescale 1ns / 1ps

// Chart engine test on the 22-note demo chart (default scroll speed).
//  - autoplay runs check the serialized judge stream, including the chords
//  - a manual run checks which notes the painter shows, and where
module tb_chart_engine;
    import pulse4_pkg::*;
    import chart_demo_pkg::*;

    localparam int S = 8;

    logic clk = 0, rst = 1, restart = 0;
    logic signed [31:0] t = 0;
    logic [3:0] press = 4'b0000;

    logic               judge_valid;
    logic [1:0]         judge;
    logic signed [15:0] error_ms;
    logic [4*S-1:0]     slot_valid;
    logic [4*S*11-1:0]  slot_y;

    chart_engine #(.S(S)) dut (
        .clk(clk), .rst(rst), .restart(restart),
        .song_time_ms(t), .speed_level(SPEED_DEFAULT),
        .press(press),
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

    // Expected note center for a time difference dt (note time - song time)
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

    task automatic restart_song();
        n_perfect = 0; n_good = 0; n_miss = 0;
        t = 0; press = 4'b0000;
        @(posedge clk); #1; restart = 1;
        @(posedge clk); #1; restart = 0;
        repeat (200) @(posedge clk); #1;
    endtask

    // Jump to a time and let the painter finish a few scans
    task automatic goto_ms(input int ms);
        t = ms;
        repeat (200) @(posedge clk); #1;
    endtask

    // Press the selected lanes once at the current time
    task automatic tap(input logic [3:0] lanes);
        press = lanes;
        @(posedge clk); #1;
        press = 4'b0000;
        repeat (200) @(posedge clk); #1;
    endtask

    // Play the whole chart: press each selected note at (note time + offset)
    task automatic autoplay(
        input string      name,
        input int         offset,
        input logic [3:0] mask,
        input int         exp_p,
        input int         exp_g,
        input int         exp_m
    );
        restart_song();

        for (int ms = 0; ms <= 11000; ms++) begin
            t = ms;
            for (int l = 0; l < 4; l++) begin
                press[l] = 1'b0;
                for (int i = 0; i < MAXN; i++) begin
                    if (mask[l] && chart_time(l, i) != CHART_END &&
                        int'(chart_time(l, i)) + offset == ms)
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

        autoplay("exact",       0, 4'b1111, 22,  0,  0);
        autoplay("60 ms late", 60, 4'b1111,  0, 22,  0);
        autoplay("no presses",  0, 4'b0000,  0,  0, 22);
        autoplay("lane 0 only", 0, 4'b0001,  5,  0, 17);

        // ---- Painter: which notes are visible, and where ----
        restart_song();

        goto_ms(0);
        check_int("t=0 lane 0 count",   n_vis(0), 1);
        check_int("t=0 lane 1 count",   n_vis(1), 0);
        check_int("t=0 lane 2 count",   n_vis(2), 0);
        check_int("t=0 lane 3 count",   n_vis(3), 0);
        check_int("t=0 lane 0 y",       y_of(0, 0), -30);
        check_int("spawn y formula",    exp_y(2000), -30);

        goto_ms(1000);
        check_int("t=1000 lane 0 count", n_vis(0), 1);
        check_int("t=1000 lane 1 count", n_vis(1), 1);
        check_int("t=1000 lane 2 count", n_vis(2), 1);
        check_int("t=1000 lane 3 count", n_vis(3), 0);
        check_int("t=1000 lane 0 y",     y_of(0, 0), 186);
        check_int("t=1000 lane 1 y",     y_of(1, 0), 78);
        check_int("t=1000 lane 2 y",     y_of(2, 0), -30);

        // A hit note disappears; the next note in the lane is already coming
        goto_ms(2000);
        tap(4'b0001);
        check_int("hit: lane 0 slot 0 hidden", slot_valid[S*0 + 0], 0);
        check_int("hit: lane 0 slot 1 shown",  slot_valid[S*0 + 1], 1);
        check_int("hit: lane 0 slot 1 y",      y_of(0, 1), -30);

        // A missed note keeps falling for the tail time, then goes away
        goto_ms(2700);
        check_int("miss: lane 1 slot 0 shown", slot_valid[S*1 + 0], 1);
        check_int("miss: lane 1 slot 0 y",     y_of(1, 0), 446);
        check_int("miss: formula",             exp_y(2500 - 2700), 446);

        goto_ms(2900);
        check_int("expired: lane 1 slot 0 is the next note", slot_valid[S*1 + 0], 1);
        check_int("expired: lane 1 slot 0 y",  y_of(1, 0), exp_y(4500 - 2900));
        check_int("expired: lane 1 slot 0 y literal", y_of(1, 0), 57);

        check_int("manual run: perfects", n_perfect, 1);
        check_int("manual run: misses",   n_miss,    1);

        if (errors == 0) $display("PASS: chart_engine");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end

    initial begin
        #2_000_000_000;
        $display("FAIL: watchdog timeout");
        $finish;
    end
endmodule
