`timescale 1ns / 1ps

// Checks the circle shape: symmetry, coverage totals, and a few exact pixels.
// Expected numbers assume NOTE_H = 76 and RING_W = 3.
module tb_shape;
    import pulse4_pkg::*;
    import shape_pkg::*;

    int errors = 0;
    int full_n = 0, any_n = 0, body_sum = 0, ring_sum = 0;

    task automatic check_int(input string name, input int got, input int expected);
        if (got != expected) begin
            errors++;
            $display("FAIL %s: got %0d, expected %0d", name, got, expected);
        end
    endtask

    initial begin
        for (int y = -2; y < NOTE_H + 2; y++) begin
            for (int x = -2; x < NOTE_H + 2; x++) begin
                if (shape_cov(SKIN_CIRCLE, x, y) == 4) full_n++;
                if (shape_cov(SKIN_CIRCLE, x, y) > 0)  any_n++;
                body_sum += shape_cov(SKIN_CIRCLE, x, y);
                ring_sum += ring_cov(SKIN_CIRCLE, x, y);

                if (shape_cov(SKIN_CIRCLE, x, y) != shape_cov(SKIN_CIRCLE, NOTE_H-1-x, y))
                    begin errors++; $display("FAIL left-right symmetry at %0d,%0d", x, y); end
                if (shape_cov(SKIN_CIRCLE, x, y) != shape_cov(SKIN_CIRCLE, x, NOTE_H-1-y))
                    begin errors++; $display("FAIL top-bottom symmetry at %0d,%0d", x, y); end
                if (shape_cov(SKIN_CIRCLE, x, y) != shape_cov(SKIN_CIRCLE, y, x))
                    begin errors++; $display("FAIL diagonal symmetry at %0d,%0d", x, y); end
                if (ring_cov(SKIN_CIRCLE, x, y) > shape_cov(SKIN_CIRCLE, x, y))
                    begin errors++; $display("FAIL ring stronger than body at %0d,%0d", x, y); end
            end
        end

        if (NOTE_H == 76 && RING_W == 3) begin
            check_int("fully covered pixels", full_n,   4404);
            check_int("touched pixels",       any_n,    4596);
            check_int("body coverage sum",    body_sum, 18032);
            check_int("ring coverage sum",    ring_sum, 2764);

            check_int("center",               shape_cov(SKIN_CIRCLE, 37, 37), 4);
            check_int("top middle",           shape_cov(SKIN_CIRCLE, 37, 0),  3);
            check_int("top row far",          shape_cov(SKIN_CIRCLE, 30, 0),  1);
            check_int("corner",               shape_cov(SKIN_CIRCLE, 0, 0),   0);
            check_int("ring left edge",       ring_cov(SKIN_CIRCLE, 0, 37),   3);
            check_int("ring next pixel",      ring_cov(SKIN_CIRCLE, 1, 37),   4);
            check_int("ring third pixel",     ring_cov(SKIN_CIRCLE, 2, 37),   4);
            check_int("ring inner edge",      ring_cov(SKIN_CIRCLE, 3, 37),   1);
            check_int("inside the ring",      ring_cov(SKIN_CIRCLE, 4, 37),   0);
            check_int("ring center",          ring_cov(SKIN_CIRCLE, 37, 37),  0);
        end

        if (errors == 0) $display("PASS: shape");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
