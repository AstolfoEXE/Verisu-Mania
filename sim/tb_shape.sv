`timescale 1ns / 1ps

// Checks the circle shape: pixel counts, symmetry, and a few exact pixels.
// Expected numbers assume NOTE_H = 40 and RING_W = 3.
module tb_shape;
    import pulse4_pkg::*;
    import shape_pkg::*;

    int errors = 0, body_n = 0, ring_n = 0;

    task automatic check(input string name, input bit got, input bit expected);
        if (got !== expected) begin
            errors++;
            $display("FAIL %s: got %0b, expected %0b", name, got, expected);
        end
    endtask

    initial begin
        for (int y = -2; y < NOTE_H + 2; y++) begin
            for (int x = -2; x < NOTE_H + 2; x++) begin
                if (shape_body(SKIN_CIRCLE, x, y)) body_n++;
                if (shape_ring(SKIN_CIRCLE, x, y)) ring_n++;

                if (shape_body(SKIN_CIRCLE, x, y) !== shape_body(SKIN_CIRCLE, NOTE_H-1-x, y))
                    begin errors++; $display("FAIL left-right symmetry at %0d,%0d", x, y); end
                if (shape_body(SKIN_CIRCLE, x, y) !== shape_body(SKIN_CIRCLE, x, NOTE_H-1-y))
                    begin errors++; $display("FAIL top-bottom symmetry at %0d,%0d", x, y); end
                if (shape_body(SKIN_CIRCLE, x, y) !== shape_body(SKIN_CIRCLE, y, x))
                    begin errors++; $display("FAIL diagonal symmetry at %0d,%0d", x, y); end
                if (shape_ring(SKIN_CIRCLE, x, y) && !shape_body(SKIN_CIRCLE, x, y))
                    begin errors++; $display("FAIL ring outside body at %0d,%0d", x, y); end
            end
        end

        if (NOTE_H == 40 && RING_W == 3) begin
            if (body_n != 1264) begin errors++; $display("FAIL body pixels: %0d, expected 1264", body_n); end
            if (ring_n != 352)  begin errors++; $display("FAIL ring pixels: %0d, expected 352",  ring_n); end

            check("center is body",       shape_body(SKIN_CIRCLE, 19, 19), 1);
            check("center is not ring",   shape_ring(SKIN_CIRCLE, 19, 19), 0);
            check("top row starts at 16", shape_body(SKIN_CIRCLE, 16, 0),  1);
            check("top row before 16",    shape_body(SKIN_CIRCLE, 15, 0),  0);
            check("top row ends at 23",   shape_body(SKIN_CIRCLE, 23, 0),  1);
            check("top row after 23",     shape_body(SKIN_CIRCLE, 24, 0),  0);
            check("left edge ring",       shape_ring(SKIN_CIRCLE, 0, 19),  1);
            check("ring is 3 px thick",   shape_ring(SKIN_CIRCLE, 2, 19),  1);
            check("inside the ring",      shape_ring(SKIN_CIRCLE, 3, 19),  0);
            check("corner is empty",      shape_body(SKIN_CIRCLE, 0, 0),   0);
        end

        if (errors == 0) $display("PASS: shape");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
