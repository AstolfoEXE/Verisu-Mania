// Score and combo panel in the left margin (x = 0..159), pixel domain.
// The playfield occupies x = 160..479, so the panel never overlaps it.
module hud_renderer
    import num_pkg::*;
    import pulse4_pkg::*;
#(
    parameter int S1 = 1,
    parameter int S2 = 2
) (
    input  logic        de,
    input  logic [9:0]  sx,
    input  logic [9:0]  sy,
    input  logic [23:0] score,
    input  logic [13:0] combo,
    input  logic [13:0] max_combo,

    output logic        hud_on,
    output logic [11:0] hud_rgb
);
    // ---- BCD ----
    wire [31:0] score_bcd;
    wire [15:0] combo_bcd, max_bcd;

    bin2bcd #(.BIN_W(24), .DIGITS(8)) bcd_score (
        .bin(score), .bcd(score_bcd)
    );
    bin2bcd #(.BIN_W(14), .DIGITS(4)) bcd_combo (
        .bin(combo), .bcd(combo_bcd)
    );
    bin2bcd #(.BIN_W(14), .DIGITS(4)) bcd_max (
        .bin(max_combo), .bcd(max_bcd)
    );

    // ---- text ----
    logic l_score, v_score, l_combo, v_combo, l_max, v_max;

    text_line #(.N(5), .SCALE(S1)) t_score_lbl (
        .sx(sx), .sy(sy), .x0(10'd16), .y0(10'd40),
        .chars("SCORE"), .on(l_score)
    );

    text_line #(.N(8), .SCALE(S2)) t_score_val (
        .sx(sx), .sy(sy), .x0(10'd14), .y0(10'd54),
        .chars(bcd_chars(score_bcd, 8)), .on(v_score)
    );

    text_line #(.N(5), .SCALE(S1)) t_combo_lbl (
        .sx(sx), .sy(sy), .x0(10'd16), .y0(10'd120),
        .chars("COMBO"), .on(l_combo)
    );

    text_line #(.N(4), .SCALE(S2)) t_combo_val (
        .sx(sx), .sy(sy), .x0(10'd30), .y0(10'd134),
        .chars(bcd4_chars(combo_bcd)), .on(v_combo)
    );

    text_line #(.N(3), .SCALE(S1)) t_max_lbl (
        .sx(sx), .sy(sy), .x0(10'd16), .y0(10'd176),
        .chars("MAX"), .on(l_max)
    );

    text_line #(.N(4), .SCALE(S2)) t_max_val (
        .sx(sx), .sy(sy), .x0(10'd30), .y0(10'd190),
        .chars(bcd4_chars(max_bcd)), .on(v_max)
    );

    // ---- compose ----
    always_comb begin
        hud_on  = de && (l_score || v_score || l_combo || v_combo || l_max || v_max);
        hud_rgb = 12'hFFF;

        if (l_score || l_combo || l_max) hud_rgb = 12'h888;
        if (v_score)                     hud_rgb = 12'hFFF;
        if (v_combo)                     hud_rgb = 12'hFE4;
        if (v_max)                       hud_rgb = 12'hA9F;
    end
endmodule
