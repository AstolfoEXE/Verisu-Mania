// Draws one line of N characters with the 8x8 font.
// SCALE must be a power of two (1, 2, 4, 8). The first character of `chars`
// is the most significant byte, so a string literal reads left to right.
// Purely combinational: feed it the current pixel (sx, sy) and OR/mux `on`.
module text_line
    import font_pkg::*;
#(
    parameter int N     = 8,
    parameter int SCALE = 2
) (
    input  logic [9:0]     sx,
    input  logic [9:0]     sy,
    input  logic [9:0]     x0,      // top-left corner of the line
    input  logic [9:0]     y0,
    input  logic [8*N-1:0] chars,
    output logic           on
);
    localparam int SH = $clog2(SCALE);

    logic [9:0] dx, dy, cx, cy;
    logic [6:0] idx;
    logic       inside;
    logic [7:0] ch;

    always_comb begin
        dx     = sx - x0;
        dy     = sy - y0;
        inside = (sx >= x0) && (sy >= y0) && (dx < N*8*SCALE) && (dy < 8*SCALE);
        cx     = dx >> SH;          // pixel position before scaling
        cy     = dy >> SH;
        idx    = cx[9:3];           // which character
        ch     = inside ? chars[8*(N-1-idx) +: 8] : 8'h20;
        on     = inside && font_pixel(ch, cy[2:0], cx[2:0]);
    end
endmodule
