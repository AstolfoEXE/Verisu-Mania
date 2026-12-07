// Draws every on-screen note in the lane under the current pixel.
// One note_renderer per slot; the strongest coverage wins where notes overlap.
module note_field
    import pulse4_pkg::*;
#(
    parameter int S = 8
) (
    input  logic               de,
    input  logic [9:0]         sx,
    input  logic [9:0]         sy,
    input  logic [4*S-1:0]     slot_valid,
    input  logic [4*S*11-1:0]  slot_y,
    input  logic [1:0]         skin,

    output logic [2:0]         note_alpha,    // 0..4
    output logic [11:0]        note_rgb
);
    logic [1:0] lane;

    always_comb begin
        lane = 2'd0;
        if      (sx >= FIELD_X + 3*LANE_W) lane = 2'd3;
        else if (sx >= FIELD_X + 2*LANE_W) lane = 2'd2;
        else if (sx >= FIELD_X +   LANE_W) lane = 2'd1;
    end

    logic [S-1:0]    vis;
    logic [S*11-1:0] ys;

    always_comb begin
        vis = slot_valid[S*lane +: S];
        ys  = slot_y[11*S*lane +: 11*S];
    end

    logic [S*3-1:0]  alphas;
    logic [S*12-1:0] rgbs;

    for (genvar k = 0; k < S; k++) begin : g_slot
        note_renderer r (
            .de(de), .sx(sx), .sy(sy),
            .note_visible(vis[k]),
            .note_lane(lane),
            .note_y(ys[11*k +: 11]),
            .skin(skin),
            .note_on(),
            .note_alpha(alphas[3*k +: 3]),
            .note_rgb(rgbs[12*k +: 12])
        );
    end

    always_comb begin
        note_alpha = 3'd0;
        for (int k = 0; k < S; k++)
            if (alphas[3*k +: 3] > note_alpha) note_alpha = alphas[3*k +: 3];
        note_rgb = rgbs[11:0];             // the color depends only on the lane
    end
endmodule
