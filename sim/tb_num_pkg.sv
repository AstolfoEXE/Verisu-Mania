`timescale 1ns / 1ps
// String helpers: digit glyphs, leading-zero blanking, percentages, grades.
module tb_num_pkg;
    import num_pkg::*;
    int errors = 0;

    task automatic check8(input int v, input int digits, input logic [63:0] exp);
        logic [63:0] got;
        begin
            automatic logic [31:0] bcd = 32'd0;
            automatic int t = v;
            for (int k = 0; k < digits; k++) begin
                bcd[4*k +: 4] = 4'(t % 10);
                t = t / 10;
            end
            got = bcd_chars(bcd, digits);
            if (got !== exp) begin
                errors++;
                $display("FAIL bcd_chars(%0d,%0d): got '%s' expected '%s'",
                         v, digits, got, exp);
            end
        end
    endtask

    task automatic checkpct(input int p, input logic [31:0] exp);
        logic [31:0] got;
        begin
            got = pct_chars(7'(p));
            if (got !== exp) begin
                errors++;
                $display("FAIL pct_chars(%0d): got '%s' expected '%s'", p, got, exp);
            end
        end
    endtask

    initial begin
        // Right aligned, leading zeros blanked. Eight characters total.
        check8(0,        8, "       0");
        check8(7,        8, "       7");
        check8(42,       8, "      42");
        check8(1000,     8, "    1000");
        check8(123456,   8, "  123456");
        check8(999999,   8, "  999999");

        // Four characters, as sliced from the low 32 bits of bcd_chars.
        check8(0,        4, "       0");
        check8(5,        4, "       5");
        check8(23,       4, "      23");
        check8(9999,     4, "    9999");

        checkpct(0,   "  0%");
        checkpct(5,   "  5%");
        checkpct(42,  " 42%");
        checkpct(66,  " 66%");
        checkpct(90,  " 90%");
        checkpct(100, "100%");

        if (grade_char(3'd4) !== "S") begin errors++; $display("FAIL grade S"); end
        if (grade_char(3'd3) !== "A") begin errors++; $display("FAIL grade A"); end
        if (grade_char(3'd0) !== "D") begin errors++; $display("FAIL grade D"); end
        if (digit_char(4'd3) !== "3") begin errors++; $display("FAIL digit 3"); end

        if (errors == 0) $display("PASS: num_pkg");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
