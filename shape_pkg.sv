// Shared shapes for notes and receptor outlines, with 4-level edge smoothing.
// (x, y) is measured in pixels from the top-left corner of the NOTE_H x NOTE_H box.
// Coverage is 0..4 (quarters of a pixel covered). The lane only
// matters for the arrow: lanes 0..3 point left, down, up, right.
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

    // Arrow and diamond are tested at four sample points per pixel. Coordinates
    // are in quarter pixels, so the box is 4*NOTE_H wide and has no rounding.
    localparam int C4       = 2*NOTE_H;                 // box center
    localparam int SHAFT4   = (2*NOTE_H*2)/5;           // arrow shaft half width
    localparam int SLANT4   = (RING_W*4*1414)/1000;     // ring width along a 45 degree edge
    localparam int STRAIGHT4 = RING_W*4;                // ring width along a straight edge

    // One upward arrow: v = distance from the tip, u = offset from the center line
    function automatic bit in_arrow(input int u, input int v, input bit inner);
        int au;
        au = (u < 0) ? -u : u;
        if (!inner)
            return (v < C4) ? (au <= v) : (au <= SHAFT4);
        return (au + SLANT4 <= v) &&
               ((v <= C4 - STRAIGHT4) ||
                (au <= SHAFT4 - STRAIGHT4 && v <= 2*C4 - STRAIGHT4));
    endfunction

    function automatic bit in_diamond(input int u, input int v, input bit inner);
        int au, av;
        au = (u < 0) ? -u : u;
        av = (v < 0) ? -v : v;
        return au + av <= (inner ? C4 - SLANT4 : C4);
    endfunction

    // Coverage 0..4 of the arrow or diamond; ring = outline only
    function automatic int poly_cov(
        input logic [1:0] skin, input logic [1:0] lane,
        input int x, input int y, input bit ring
    );
        int  n, px, py, u, v;
        bit  outer, inner;
        n = 0;
        for (int j = 0; j < 2; j++) begin
            for (int i = 0; i < 2; i++) begin
                px = 4*x + 1 + 2*i;
                py = 4*y + 1 + 2*j;
                if (skin == SKIN_ARROW) begin
                    case (lane)                      // rotate the up arrow
                        2'd0:    begin u = py - C4; v = px;        end  // left
                        2'd1:    begin u = px - C4; v = 2*C4 - py; end  // down
                        2'd2:    begin u = px - C4; v = py;        end  // up
                        default: begin u = py - C4; v = 2*C4 - px; end  // right
                    endcase
                    outer = in_arrow(u, v, 1'b0);
                    inner = in_arrow(u, v, 1'b1);
                end else begin
                    outer = in_diamond(px - C4, py - C4, 1'b0);
                    inner = in_diamond(px - C4, py - C4, 1'b1);
                end
                if (outer && !(ring && inner)) n++;
            end
        end
        return n;
    endfunction

    // Filled body of a shaped note (also used for the pressed receptor fill)
    function automatic int shape_cov(
        input logic [1:0] skin, input logic [1:0] lane, input int x, input int y
    );
        if (x < 0 || y < 0 || x >= NOTE_H || y >= NOTE_H) return 0;
        if (skin == SKIN_ARROW || skin == SKIN_DIAMOND)
            return poly_cov(skin, lane, x, y, 1'b0);
        return circle_cov(x, y, NOTE_H);
    endfunction

    // Outline only
    function automatic int ring_cov(
        input logic [1:0] skin, input logic [1:0] lane, input int x, input int y
    );
        int c;
        if (x < 0 || y < 0 || x >= NOTE_H || y >= NOTE_H) return 0;
        if (skin == SKIN_ARROW || skin == SKIN_DIAMOND)
            return poly_cov(skin, lane, x, y, 1'b1);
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
