// Shared shapes for notes and receptor outlines.
// (x, y) is measured in pixels from the top-left corner of the NOTE_H x NOTE_H box.
// Arrow and diamond will be added here in the skin phase; for now every shaped
// skin draws a circle.
package shape_pkg;
    import pulse4_pkg::*;

    // Doubled coordinates keep an even-diameter circle perfectly symmetric.
    // d is the diameter in pixels (NOTE_H for the outer edge).
    function automatic logic circle_in(input int x, input int y, input int d);
        int u, v;
        u = 2*x + 1 - NOTE_H;
        v = 2*y + 1 - NOTE_H;
        return (u*u + v*v) <= d*d;
    endfunction

    function automatic logic shape_body(input logic [1:0] skin, input int x, input int y);
        if (x < 0 || y < 0 || x >= NOTE_H || y >= NOTE_H) return 1'b0;
        return circle_in(x, y, NOTE_H);
    endfunction

    function automatic logic shape_ring(input logic [1:0] skin, input int x, input int y);
        if (x < 0 || y < 0 || x >= NOTE_H || y >= NOTE_H) return 1'b0;
        return circle_in(x, y, NOTE_H) && !circle_in(x, y, NOTE_H - 2*RING_W);
    endfunction
endpackage
