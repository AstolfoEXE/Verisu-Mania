`timescale 1ns / 1ps

module tb_lane_judge;
    logic clk = 0, rst = 1, note_valid = 0, press = 0;
    logic signed [31:0] t = 0, note_time = 3000;
    logic               judge_valid;
    logic [1:0]         judge;
    logic signed [15:0] error_ms;

    lane_judge dut (
        .clk(clk), .rst(rst), .song_time_ms(t),
        .note_valid(note_valid), .note_time_ms(note_time), .press(press),
        .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms)
    );

    always #5 clk = ~clk;

    int errors = 0, count = 0;
    logic [1:0] got_judge;
    int         got_err;

    always @(posedge clk) if (judge_valid) begin
        count++; got_judge = judge; got_err = error_ms;
    end

    task automatic scenario(
        input string name, input int p1, input int p2, input bit valid,
        input int exp_count, input int exp_judge, input int exp_err
    );
        count = 0;
        t = 2800; press = 0;          // start before the note, never overdue
        rst = 1; note_valid = 0; repeat (3) @(posedge clk); #1;
        rst = 0; note_valid = valid; repeat (2) @(posedge clk); #1;

        for (int ms = 2800; ms <= 3200; ms++) begin
            t     = ms;
            press = (ms == p1) || (ms == p2);
            @(posedge clk); #1;
            press = 0;
            repeat (2) @(posedge clk); #1;
        end
        repeat (5) @(posedge clk); #1;

        if (count != exp_count) begin
            errors++; $display("FAIL %s: %0d results, expected %0d", name, count, exp_count);
        end else if (exp_count == 1) begin
            if (got_judge != exp_judge || got_err != exp_err) begin
                errors++;
                $display("FAIL %s: judge=%0d err=%0d, expected %0d / %0d",
                         name, got_judge, got_err, exp_judge, exp_err);
            end
        end
    endtask

    initial begin
        //             name          p1    p2  valid cnt j   err
        scenario("exact",         3000,  -1, 1,   1, 1,    0);
        scenario("late 40",       3040,  -1, 1,   1, 1,   40);
        scenario("late 41",       3041,  -1, 1,   1, 2,   41);
        scenario("early 40",      2960,  -1, 1,   1, 1,  -40);
        scenario("early 41",      2959,  -1, 1,   1, 2,  -41);
        scenario("late 100",      3100,  -1, 1,   1, 2,  100);
        scenario("early 100",     2900,  -1, 1,   1, 2, -100);
        scenario("too early",     2899,  -1, 1,   1, 3,  101);  // ignored, then miss
        scenario("no press",        -1,  -1, 1,   1, 3,  101);
        scenario("press at 3101", 3101,  -1, 1,   1, 3,  101);  // miss wins
        scenario("double press",  3000, 3001, 1,  1, 1,    0);  // one result only
        scenario("early + good",  2850, 3010, 1,  1, 1,   10);  // early press ignored
        scenario("no note",       3000,  -1, 0,   0, 0,    0);

        if (errors == 0) $display("PASS: lane_judge");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
