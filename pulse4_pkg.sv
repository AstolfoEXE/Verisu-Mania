package pulse4_pkg;
    localparam int FIELD_X  = 160;
    localparam int LANE_W   = 80;
    localparam int HIT_Y    = 400;
    localparam int HIT_H    = 4;
    localparam int HIT_C    = HIT_Y + HIT_H/2;   // 402: note center at target time
    localparam int NOTE_H   = 40;                // square note box; circle diameter
    localparam int BAR_H    = 16;                // bar skin height
    localparam int NOTE_PAD = 6;                 // bar skin horizontal inset inside a lane
    localparam int RING_W   = 3;                 // outline thickness for shaped skins

    localparam logic [1:0] SKIN_BAR     = 2'd0;
    localparam logic [1:0] SKIN_CIRCLE  = 2'd1;
    localparam logic [1:0] SKIN_ARROW   = 2'd2;  // not drawn yet
    localparam logic [1:0] SKIN_DIAMOND = 2'd3;  // not drawn yet
endpackage
