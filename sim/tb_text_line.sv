`timescale 1ns / 1ps

// Counts lit pixels for known glyphs and spot-checks a few exact pixels.
// 'I' has 11 lit pixels (3 + 5x1 + 3), so scale 2 gives 44 and "II" gives 22.
module tb_text_line;
    logic [9:0] sx = 0, sy = 0;
    logic [9:0] x0 = 10'd10, y0 = 10'd5;

    logic on_i1, on_i2, on_ii, on_lower, on_unknown, on_perfect;

    text_line #(.N(1), .SCALE(1)) u_i1      (.sx(sx), .sy(sy), .x0(x0), .y0(y0), .chars("I"),       .on(on_i1));
    text_line #(.N(1), .SCALE(2)) u_i2      (.sx(sx), .sy(sy), .x0(x0), .y0(y0), .chars("I"),       .on(on_i2));
    text_line #(.N(2), .SCALE(1)) u_ii      (.sx(sx), .sy(sy), .x0(x0), .y0(y0), .chars("II"),      .on(on_ii));
    text_line #(.N(1), .SCALE(1)) u_lower   (.sx(sx), .sy(sy), .x0(x0), .y0(y0), .chars("i"),       .on(on_lower));
    text_line #(.N(1), .SCALE(1)) u_unknown (.sx(sx), .sy(sy), .x0(x0), .y0(y0), .chars("~"),       .on(on_unknown));
    text_line #(.N(7), .SCALE(1)) u_perfect (.sx(sx), .sy(sy), .x0(x0), .y0(y0), .chars("PERFECT"), .on(on_perfect));

    int c_i1 = 0, c_i2 = 0, c_ii = 0, c_lower = 0, c_unknown = 0;
    int errors = 0;

    task automatic check_int(input string name, input int got, input int expected);
        if (got != expected) begin
            errors++; $display("FAIL %s: got %0d, expected %0d", name, got, expected);
        end
    endtask

    task automatic check_pixel(input string name, input int x, input int y, input bit expected);
        sx = x; sy = y; #1;
        if (on_perfect !== expected) begin
            errors++; $display("FAIL %s: pixel (%0d,%0d) = %b, expected %b", name, x, y, on_perfect, expected);
        end
    endtask

    initial begin
        for (int y = 0; y < 60; y++) begin
            for (int x = 0; x < 100; x++) begin
                sx = x; sy = y; #1;
                c_i1      += on_i1;
                c_i2      += on_i2;
                c_ii      += on_ii;
                c_lower   += on_lower;
                c_unknown += on_unknown;
            end
        end

        check_int("I scale 1",     c_i1,      11);
        check_int("I scale 2",     c_i2,      44);
        check_int("II",            c_ii,      22);
        check_int("lowercase i",   c_lower,   11);
        check_int("unknown char",  c_unknown,  0);

        // 'P' occupies x = 10..17, y = 5..12. Its first row after the blank row is .####...
        check_pixel("P left of bar",  10, 6, 0);
        check_pixel("P bar start",    11, 6, 1);
        check_pixel("P bar end",      14, 6, 1);
        check_pixel("P right of bar", 15, 6, 0);
        check_pixel("P blank row",    11, 5, 0);
        // 'E' starts at x = 18; its top bar is 0x7C (columns 1..5).
        check_pixel("E left",         18, 6, 0);
        check_pixel("E bar start",    19, 6, 1);
        check_pixel("E bar end",      23, 6, 1);
        check_pixel("E bottom bar",   19, 12, 1);

        if (errors == 0) $display("PASS: text_line");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
