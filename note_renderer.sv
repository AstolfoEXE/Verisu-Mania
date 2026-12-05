module note_renderer
    import pulse4_pkg::*;
    import shape_pkg::*;
(
    input  logic               de,
    input  logic [9:0]         sx,
    input  logic [9:0]         sy,
    input  logic               note_visible,
    input  logic [1:0]         note_lane,
    input  logic signed [10:0] note_y,
    input  logic [1:0]         skin,

    output logic               note_on,       // any coverage at all
    output logic [2:0]         note_alpha,    // 0..4, blend weight of note_rgb
    output logic [11:0]        note_rgb
);
    int lane_x0, y_c, lx, ly, bar_top, alpha;

    always_comb begin
        lx      = 0;
        ly      = 0;
        bar_top = 0;
        alpha   = 0;
        lane_x0 = FIELD_X + int'(note_lane) * LANE_W;
        y_c     = int'(note_y);                    // sign-extends

        if (skin == SKIN_BAR) begin
            bar_top = y_c - BAR_H/2;
            if ((int'(sx) >= lane_x0 + NOTE_PAD) &&
                (int'(sx) <  lane_x0 + LANE_W - NOTE_PAD) &&
                (int'(sy) >= bar_top) && (int'(sy) < bar_top + BAR_H))
                alpha = 4;
        end else begin
            lx    = int'(sx) - (lane_x0 + (LANE_W - NOTE_H)/2);
            ly    = int'(sy) - (y_c - NOTE_H/2);
            alpha = shape_cov(skin, note_lane, lx, ly);
        end

        note_alpha = (de && note_visible) ? 3'(alpha) : 3'd0;
        note_on    = (note_alpha != 3'd0);

        case (note_lane)
            2'd0:    note_rgb = 12'h5DF;
            2'd1:    note_rgb = 12'hB8F;
            2'd2:    note_rgb = 12'hF96;
            default: note_rgb = 12'h7EA;
        endcase
    end
endmodule
