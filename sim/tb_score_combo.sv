`timescale 1ns / 1ps
// Score, combo and counter behaviour, including the max-combo latch and reset.
module tb_score_combo;
    logic clk = 0, rst = 1, clear = 0, judge_valid = 0;
    logic [1:0] judge = 2'd0;

    logic [23:0] score;
    logic [13:0] combo, max_combo, cnt_p, cnt_g, cnt_m;
    logic [31:0] acc_num, acc_den;

    int errors = 0;

    score_combo dut (
        .clk(clk), .rst(rst), .clear(clear),
        .judge_valid(judge_valid), .judge(judge),
        .score(score), .combo(combo), .max_combo(max_combo),
        .cnt_p(cnt_p), .cnt_g(cnt_g), .cnt_m(cnt_m),
        .acc_num(acc_num), .acc_den(acc_den)
    );

    always #5 clk = ~clk;

    task automatic hit(input logic [1:0] j);
        judge       = j;
        judge_valid = 1'b1;
        @(posedge clk); #1;
        judge_valid = 1'b0;
        @(posedge clk); #1;
    endtask

    task automatic check(input int exp_score, input int exp_combo, input int exp_max,
                         input int exp_p, input int exp_g, input int exp_m,
                         input int exp_num, input int exp_den, input string what);
        if (score !== exp_score || combo !== exp_combo || max_combo !== exp_max ||
            cnt_p !== exp_p || cnt_g !== exp_g || cnt_m !== exp_m ||
            acc_num !== exp_num || acc_den !== exp_den) begin
            errors++;
            $display("FAIL %s: score=%0d combo=%0d max=%0d P/G/M=%0d/%0d/%0d num/den=%0d/%0d",
                     what, score, combo, max_combo, cnt_p, cnt_g, cnt_m, acc_num, acc_den);
        end
    endtask

    initial begin
        repeat (3) @(posedge clk); #1;
        rst = 0;
        check(0, 0, 0, 0, 0, 0, 0, 0, "after reset");

        hit(2'd1); hit(2'd1); hit(2'd1);
        check(900, 3, 3, 3, 0, 0, 900, 900, "three perfects");

        hit(2'd2);
        check(1000, 4, 4, 3, 1, 0, 1000, 1200, "one good");

        hit(2'd3);
        check(1000, 0, 4, 3, 1, 1, 1000, 1500, "one miss resets combo");

        hit(2'd1); hit(2'd1);
        check(1600, 2, 4, 5, 1, 1, 1600, 2100, "combo rebuild does not beat max");

        // A single miss must not lose the max combo.
        if (max_combo !== 14'd4) begin errors++; $display("FAIL max combo lost"); end

        clear = 1; @(posedge clk); #1; clear = 0; @(posedge clk); #1;
        check(0, 0, 0, 0, 0, 0, 0, 0, "clear for new song");

        if (errors == 0) $display("PASS: score_combo");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
