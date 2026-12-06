// Results panel: full-screen summary shown after the song ends.
// Pixel domain, purely combinational.
module results_renderer
    import num_pkg::*;
    import pulse4_pkg::*;
#(
    parameter int S2 = 2,   // normal text
    parameter int S4 = 4    // grade letter
) (
    input  logic        de,
    input  logic [9:0]  sx,
    input  logic [9:0]  sy,
    input  logic [23:0] score,
    input  logic [13:0] max_combo,
    input  logic [13:0] cnt_p,
    input  logic [13:0] cnt_g,
    input  logic [13:0] cnt_m,
    input  logic [6:0]  percent,
    input  logic [2:0]  grade,

    output logic        res_on,
    output logic [11:0] res_rgb
);
    // ---- BCD ----
    wire [31:0] score_bcd;
    wire [15:0] max_bcd, p_bcd, g_bcd, m_bcd;

    bin2bcd #(.BIN_W(24), .DIGITS(8)) bcd_score (.bin(score),     .bcd(score_bcd));
    bin2bcd #(.BIN_W(14), .DIGITS(4)) bcd_max   (.bin(max_combo), .bcd(max_bcd));
    bin2bcd #(.BIN_W(14), .DIGITS(4)) bcd_p     (.bin(cnt_p),     .bcd(p_bcd));
    bin2bcd #(.BIN_W(14), .DIGITS(4)) bcd_g     (.bin(cnt_g),     .bcd(g_bcd));
    bin2bcd #(.BIN_W(14), .DIGITS(4)) bcd_m     (.bin(cnt_m),     .bcd(m_bcd));

    // ---- text ----
    logic hdr;
    logic l_score, v_score, l_max, v_max;
    logic l_p, v_p, l_g, v_g, l_m, v_m;
    logic l_acc, v_acc, l_grade, v_grade, go;

    text_line #(.N(7), .SCALE(S2)) t_hdr (
        .sx(sx), .sy(sy), .x0(10'd264), .y0(10'd48),
        .chars("RESULTS"), .on(hdr)
    );

    text_line #(.N(5), .SCALE(S2)) t_l_score (
        .sx(sx), .sy(sy), .x0(10'd170), .y0(10'd100),
        .chars("SCORE"), .on(l_score)
    );
    text_line #(.N(8), .SCALE(S2)) t_v_score (
        .sx(sx), .sy(sy), .x0(10'd300), .y0(10'd100),
        .chars(bcd_chars(score_bcd, 8)), .on(v_score)
    );

    text_line #(.N(9), .SCALE(S2)) t_l_max (
        .sx(sx), .sy(sy), .x0(10'd170), .y0(10'd148),
        .chars("MAX COMBO"), .on(l_max)
    );
    text_line #(.N(4), .SCALE(S2)) t_v_max (
        .sx(sx), .sy(sy), .x0(10'd340), .y0(10'd148),
        .chars(bcd4_chars(max_bcd)), .on(v_max)
    );

    text_line #(.N(7), .SCALE(S2)) t_l_p (
        .sx(sx), .sy(sy), .x0(10'd170), .y0(10'd196),
        .chars("PERFECT"), .on(l_p)
    );
    text_line #(.N(4), .SCALE(S2)) t_v_p (
        .sx(sx), .sy(sy), .x0(10'd340), .y0(10'd196),
        .chars(bcd4_chars(p_bcd)), .on(v_p)
    );

    text_line #(.N(4), .SCALE(S2)) t_l_g (
        .sx(sx), .sy(sy), .x0(10'd170), .y0(10'd244),
        .chars("GOOD"), .on(l_g)
    );
    text_line #(.N(4), .SCALE(S2)) t_v_g (
        .sx(sx), .sy(sy), .x0(10'd340), .y0(10'd244),
        .chars(bcd4_chars(g_bcd)), .on(v_g)
    );

    text_line #(.N(4), .SCALE(S2)) t_l_m (
        .sx(sx), .sy(sy), .x0(10'd170), .y0(10'd292),
        .chars("MISS"), .on(l_m)
    );
    text_line #(.N(4), .SCALE(S2)) t_v_m (
        .sx(sx), .sy(sy), .x0(10'd340), .y0(10'd292),
        .chars(bcd4_chars(m_bcd)), .on(v_m)
    );

    text_line #(.N(8), .SCALE(S2)) t_l_acc (
        .sx(sx), .sy(sy), .x0(10'd170), .y0(10'd340),
        .chars("ACCURACY"), .on(l_acc)
    );
    text_line #(.N(4), .SCALE(S2)) t_v_acc (
        .sx(sx), .sy(sy), .x0(10'd340), .y0(10'd340),
        .chars(pct_chars(percent)), .on(v_acc)
    );

    text_line #(.N(5), .SCALE(S2)) t_l_grade (
        .sx(sx), .sy(sy), .x0(10'd170), .y0(10'd388),
        .chars("GRADE"), .on(l_grade)
    );
    text_line #(.N(1), .SCALE(S4)) t_v_grade (
        .sx(sx), .sy(sy), .x0(10'd340), .y0(10'd384),
        .chars(grade_char(grade)), .on(v_grade)
    );

    text_line #(.N(11), .SCALE(S2)) t_go (
        .sx(sx), .sy(sy), .x0(10'd232), .y0(10'd436),
        .chars("PRESS ENTER"), .on(go)
    );

    // ---- compose ----
    always_comb begin
        res_on  = de;
        res_rgb = 12'h012;

        if (hdr)     res_rgb = 12'hFFF;
        if (l_score || l_max || l_p || l_g || l_m || l_acc || l_grade)
            res_rgb = 12'h999;
        if (v_score || v_max || v_p || v_g || v_m || v_acc)
            res_rgb = 12'hFE4;
        if (v_grade) res_rgb = 12'h6F8;
        if (go)      res_rgb = 12'h6F8;
    end
endmodule
