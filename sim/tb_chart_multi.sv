`timescale 1ns / 1ps

// Multi-song chart test (chart_engine with MULTI = 1) on the chart_data_pkg.
// First checks the tables of all nine slots (inside the memory, strictly
// ascending times), then plays the first 11 seconds of three charts with a
// perfect player and with no player at all.
module tb_chart_multi;
    import pulse4_pkg::*;
    import chart_data_pkg::*;

    localparam int S    = 8;
    localparam int TEND = 11000;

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

    task automatic check_int(input string name, input int got, input int expected);
        if (got != expected) begin
            errors++;
            $display("FAIL %s: got %0d, expected %0d", name, got, expected);
        end
    endtask

    task automatic check_true(input string name, input bit ok);
        if (!ok) begin
            errors++;
            $display("FAIL %s", name);
        end
    endtask

    // Notes of a chart (all lanes) with time <= ms
    function automatic int count_upto(input int slot, input int ms);
        int c;
        c = 0;
        for (int l = 0; l < 4; l++)
            for (int i = 0; i < chart_count(slot, l); i++)
                if (int'(lane_time(l, chart_base(slot, l) + i)) <= ms) c++;
        return c;
    endfunction

    // Every chart stays inside the memory and its times strictly ascend
    task automatic check_structure;
        for (int s = 0; s < NUM_SLOTS; s++) begin
            for (int l = 0; l < 4; l++) begin
                int b, n;
                b = chart_base(s, l);
                n = chart_count(s, l);
                check_true($sformatf("slot %0d lane %0d inside memory", s, l), (b + n) <= DEPTH);
                check_true($sformatf("slot %0d lane %0d not empty", s, l), n > 0);
                for (int i = 1; i < n; i++)
                    if (lane_time(l, b + i) <= lane_time(l, b + i - 1)) begin
                        errors++;
                        $display("FAIL slot %0d lane %0d: times not ascending at %0d", s, l, i);
                    end
            end
        end
    endtask

    // Press map of the chart that is being played: pat[lane][ms]
    logic [TEND:0] pat [4];

    task automatic start_slot(input int slot);
        for (int l = 0; l < 4; l++) begin
            song_base [ADDR_W*l +: ADDR_W] = ADDR_W'(chart_base(slot, l));
            song_count[ADDR_W*l +: ADDR_W] = ADDR_W'(chart_count(slot, l));
            pat[l] = '0;
            for (int i = 0; i < chart_count(slot, l); i++) begin
                int tm;
                tm = int'(lane_time(l, chart_base(slot, l) + i));
                if (tm <= TEND) pat[l][tm] = 1'b1;
            end
        end
        n_perfect = 0; n_good = 0; n_miss = 0;
        t = 0; press = 4'b0000;
        @(posedge clk); #1; restart = 1;
        @(posedge clk); #1; restart = 0;
        repeat (200) @(posedge clk); #1;
    endtask

    // Play the first 11 s of a chart; silent = 1 plays nothing
    task automatic play(input int slot, input bit silent);
        start_slot(slot);
        for (int ms = 0; ms <= TEND; ms++) begin
            t = ms;
            for (int l = 0; l < 4; l++)
                press[l] = !silent && pat[l][ms];
            @(posedge clk); #1;
            press = 4'b0000;
            repeat (2) @(posedge clk); #1;
        end
        repeat (200) @(posedge clk); #1;
    endtask

    task automatic perfect_run(input string name, input int slot);
        play(slot, 1'b0);
        check_int({name, ": perfect"}, n_perfect, count_upto(slot, TEND));
        check_int({name, ": good"},    n_good,    0);
        check_int({name, ": miss"},    n_miss,    0);
    endtask

    initial begin
        repeat (5) @(posedge clk); #1;
        rst = 0;
        repeat (5) @(posedge clk); #1;

        check_structure();

        perfect_run("Everything Will Freeze easy", 0);
        perfect_run("Everything Will Freeze hard", 2);
        perfect_run("Black Knight normal",         4);
        perfect_run("Heat Abnormal hard",          8);

        // Nobody plays: every note that is long gone has to be a miss
        play(2, 1'b1);
        check_int("hard, no presses: perfect", n_perfect, 0);
        check_true("hard, no presses: misses", n_miss >= count_upto(2, 8000));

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
