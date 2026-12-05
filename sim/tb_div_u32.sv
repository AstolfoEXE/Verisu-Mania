`timescale 1ns / 1ps
// 32-bit restoring divider: quotient, remainder and the divide-by-zero guard.
module tb_div_u32;
    logic clk = 0, rst = 1, start = 0;
    logic [31:0] numer = 0, denom = 0;
    logic [31:0] quot, rem;
    logic busy, done;

    int errors = 0;

    div_u32 dut (
        .clk(clk), .rst(rst), .start(start),
        .numer(numer), .denom(denom),
        .quot(quot), .rem(rem), .busy(busy), .done(done)
    );

    always #5 clk = ~clk;

    task automatic divide(input int n, input int d, input int exp_q, input int exp_r);
        numer = 32'(n);
        denom = 32'(d);
        start = 1'b1;
        @(posedge clk); #1;
        start = 1'b0;
        begin : wait_done
            int guard = 0;
            while (!done && guard < 200) begin
                @(posedge clk); #1;
                guard++;
            end
            if (!done) begin
                errors++;
                $display("FAIL %0d/%0d: divider did not finish", n, d);
                disable wait_done;
            end
            if (quot !== 32'(exp_q) || rem !== 32'(exp_r)) begin
                errors++;
                $display("FAIL %0d/%0d: got q=%0d r=%0d, expected %0d/%0d",
                         n, d, quot, rem, exp_q, exp_r);
            end
        end
        @(posedge clk); #1;
    endtask

    initial begin
        repeat (3) @(posedge clk); #1;
        rst = 0; @(posedge clk); #1;

        divide(1000, 300, 3, 100);
        divide(900,  900, 1, 0);
        divide(100,  100, 1, 0);
        divide(0,    300, 0, 0);
        divide(2500000, 300, 8333, 100);
        divide(16777215, 300, 55924, 15);
        divide(100000, 300, 333, 100);
        divide(500,  0, 0, 0);          // divide by zero is guarded

        if (errors == 0) $display("PASS: div_u32");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
