// Shared shapes for notes and receptor outlines, with 4-level edge smoothing.
// (x, y) is measured in pixels from the top-left corner of the NOTE_H x NOTE_H box.
// Coverage is 0..4 (quarters of a pixel covered). Arrow and diamond will be added
// here in the skin phase; for now every shaped skin draws a circle.
package shape_pkg;
    import pulse4_pkg::*;

    // Coverage of a circle of diameter d centered in the box. Doubled coordinates
    // keep an even-diameter circle perfectly symmetric. With rho2 = 2 * distance
    // from the pixel center to the circle center, coverage falls from 4 to 0 as
    // rho2 goes from d-1 to d+0.5 (all comparisons are scaled by 4 to stay integer).
    function automatic int circle_cov(input int x, input int y, input int d);
        int u, v, s;
        u = 2*x + 1 - NOTE_H;
        v = 2*y + 1 - NOTE_H;
        s = 4 * (u*u + v*v);
        if      (s <= (2*d - 2) * (2*d - 2)) return 4;
        else if (s <= (2*d - 1) * (2*d - 1)) return 3;
        else if (s <= (2*d    ) * (2*d    )) return 2;
        else if (s <= (2*d + 1) * (2*d + 1)) return 1;
        else                                 return 0;
    endfunction

    // Filled body of a shaped note (also used for the pressed receptor fill)
    function automatic int shape_cov(input logic [1:0] skin, input int x, input int y);
        if (x < 0 || y < 0 || x >= NOTE_H || y >= NOTE_H) return 0;
        return circle_cov(x, y, NOTE_H);
    endfunction

    // Outline only: outer shape minus the shape shrunk by RING_W on every side
    function automatic int ring_cov(input logic [1:0] skin, input int x, input int y);
        int c;
        if (x < 0 || y < 0 || x >= NOTE_H || y >= NOTE_H) return 0;
        c = circle_cov(x, y, NOTE_H) - circle_cov(x, y, NOTE_H - 2*RING_W);
        return (c < 0) ? 0 : c;
    endfunction

    // Mix two 12-bit colors: a = 0 gives bg, a = 4 gives fg
    function automatic logic [11:0] blend12(
        input logic [11:0] fg,
        input logic [11:0] bg,
        input int          a
    );
        int r, g, b;
        r = (a * int'(fg[11:8]) + (4 - a) * int'(bg[11:8])) / 4;
        g = (a * int'(fg[7:4])  + (4 - a) * int'(bg[7:4]))  / 4;
        b = (a * int'(fg[3:0])  + (4 - a) * int'(bg[3:0]))  / 4;
        return {r[3:0], g[3:0], b[3:0]};
    endfunction
endpackage
