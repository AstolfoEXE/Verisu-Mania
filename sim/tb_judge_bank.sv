`timescale 1ns / 1ps

// Autoplay test for the 22-note demo chart. Each run restarts the chart and
// presses every selected note at (note time + offset), then counts results.
module tb_judge_bank;
    import chart_demo_pkg::*;

    logic clk = 0, rst = 1, restart = 0;
    logic signed [31:0] t = 0;
    logic [3:0] press = 4'b0000;
    logic [3:0]  judge_valid;
    logic [7:0]  judge;
    logic [63:0] error_ms;

    judge_bank dut (
        .clk(clk), .rst(rst), .restart(restart),
        .song_time_ms(t), .press(press),
        .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms)
    );

    always #5 clk = ~clk;

    int n_perfect = 0, n_good = 0, n_miss = 0, errors = 0;

    always @(posedge clk) begin
        for (int l = 0; l < 4; l++) begin
            if (judge_valid[l]) begin
                case (judge[2*l +: 2])
                    2'd1:    n_perfect++;
                    2'd2:    n_good++;
                    2'd3:    n_miss++;
                    default: ;
                endcase
            end
        end
    end

    task automatic run(
        input string      name,
        input int         offset,
        input logic [3:0] mask,
        input int         exp_p,
        input int         exp_g,
        input int         exp_m
    );
        n_perfect = 0; n_good = 0; n_miss = 0;
        t = 0; press = 4'b0000;
        @(posedge clk); #1; restart = 1;
        @(posedge clk); #1; restart = 0;
        repeat (3) @(posedge clk); #1;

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
        repeat (10) @(posedge clk); #1;

        if (n_perfect != exp_p || n_good != exp_g || n_miss != exp_m) begin
            errors++;
            $display("FAIL %s: P/G/M = %0d/%0d/%0d, expected %0d/%0d/%0d",
                     name, n_perfect, n_good, n_miss, exp_p, exp_g, exp_m);
        end else begin
            $display("ok   %s: P/G/M = %0d/%0d/%0d", name, n_perfect, n_good, n_miss);
        end
    endtask

    initial begin
        repeat (5) @(posedge clk); #1;
        rst = 0;
        repeat (3) @(posedge clk); #1;

        //  name              offset  lanes   P   G   M
        run("exact",              0, 4'b1111, 22,  0,  0);
        run("60 ms late",        60, 4'b1111,  0, 22,  0);
        run("60 ms early",      -60, 4'b1111,  0, 22,  0);
        run("no presses",         0, 4'b0000,  0,  0, 22);
        run("lane 0 only",        0, 4'b0001,  5,  0, 17);
        run("exact again",        0, 4'b1111, 22,  0,  0);

        if (errors == 0) $display("PASS: judge_bank");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
