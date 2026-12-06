// Numeric helpers for on-screen numbers: digit glyphs, BCD → ASCII strings,
// percentage strings and grade letters.
package num_pkg;
    // One ASCII character for a decimal digit; anything above 9 is a blank.
    function automatic logic [7:0] digit_char(input logic [3:0] d);
        digit_char = (d <= 4'd9) ? 8'(8'h30 + d) : 8'h20;
    endfunction

    // Right-aligned decimal string of `digits` BCD digits inside 8 characters.
    // Leading zeros become blanks. Take the low 8*N bits for text_line #(.N(N)).
    function automatic logic [63:0] bcd_chars(input logic [31:0] bcd, input int digits);
        logic [63:0] s;
        logic        seen;
        logic [3:0]  d;

        s    = {8{8'h20}};
        seen = 1'b0;

        for (int k = 0; k < digits; k++) begin
            d = bcd[4*(digits-1-k) +: 4];
            if (d != 4'd0) seen = 1'b1;
            if (seen) s[8*(digits-1-k) +: 8] = digit_char(d);
        end

        // A value of zero still needs one visible digit.
        if (!seen) s[7:0] = "0";

        return s;
    endfunction


    // Four-digit helper: some tools reject a part-select of a function call in a
    // port connection, so this returns exactly 32 bits (4 characters).
    function automatic logic [31:0] bcd4_chars(input logic [15:0] bcd);
        logic [63:0] s;
        s = bcd_chars({16'd0, bcd}, 4);
        bcd4_chars = s[31:0];
    endfunction

    // Percentage 0..100 shown as up to three digits plus '%' (4 characters).
    function automatic logic [31:0] pct_chars(input logic [6:0] pct);
        logic [9:0]  r;
        logic [3:0]  h, t, u;
        logic [31:0] s;

        r = {3'b000, pct};
        h = 4'd0;
        t = 4'd0;

        for (int i = 0; i < 2; i++)  if (r >= 10'd100) begin r = r - 10'd100; h = h + 4'd1; end
        for (int i = 0; i < 10; i++) if (r >= 10'd10)  begin r = r - 10'd10;  t = t + 4'd1; end
        u = r[3:0];

        s[31:24] = (h != 4'd0) ? digit_char(h) : 8'h20;
        s[23:16] = (h != 4'd0 || t != 4'd0) ? digit_char(t) : 8'h20;
        s[15:8]  = digit_char(u);
        s[7:0]   = "%";

        return s;
    endfunction

    // Grade letter from the grade code produced in the top level.
    function automatic logic [7:0] grade_char(input logic [2:0] g);
        case (g)
            3'd4:    grade_char = "S";
            3'd3:    grade_char = "A";
            3'd2:    grade_char = "B";
            3'd1:    grade_char = "C";
            default: grade_char = "D";
        endcase
    endfunction
endpackage
