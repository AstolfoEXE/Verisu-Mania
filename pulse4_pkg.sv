package pulse4_pkg;
    localparam int FIELD_X  = 160;
    localparam int LANE_W   = 80;
    localparam int HIT_Y    = 400;
    localparam int HIT_H    = 4;
    localparam int HIT_C    = HIT_Y + HIT_H/2;   // 402: note center at target time
    localparam int NOTE_H   = 60;                // square note box; circle diameter
    localparam int BAR_H    = 16;                // bar skin height
    localparam int NOTE_PAD = 6;                 // bar skin horizontal inset inside a lane
    localparam int RING_W   = 3;                 // outline thickness for shaped skins

    localparam logic [1:0] SKIN_BAR     = 2'd0;
    localparam logic [1:0] SKIN_CIRCLE  = 2'd1;
    localparam logic [1:0] SKIN_ARROW   = 2'd2;  // left, down, up, right
    localparam logic [1:0] SKIN_DIAMOND = 2'd3;

    // Scroll speed: level 0 (slow) .. 7 (fast). Level 3 is the default.
    localparam logic [2:0] SPEED_DEFAULT = 3'd3;
    function automatic int approach_ms(input logic [2:0] level);
        case (level)
            3'd0:    return 3000;
            3'd1:    return 2600;
            3'd2:    return 2300;
            3'd3:    return 2000;
            3'd4:    return 1700;
            3'd5:    return 1400;
            3'd6:    return 1100;
            default: return 800;
        endcase
    endfunction

    // PS/2 set 2 scan codes, packed {lane 4, lane 3, lane 2, lane 1} = K J F D
    localparam logic [31:0] DEFAULT_BINDS = 32'h423B2B23;

    // Scan code to ASCII for keys that may be bound (letters and digits), else 0
    function automatic logic [7:0] key_char(input logic [7:0] code);
        case (code)
            8'h1C: return "A"; 8'h32: return "B"; 8'h21: return "C"; 8'h23: return "D";
            8'h24: return "E"; 8'h2B: return "F"; 8'h34: return "G"; 8'h33: return "H";
            8'h43: return "I"; 8'h3B: return "J"; 8'h42: return "K"; 8'h4B: return "L";
            8'h3A: return "M"; 8'h31: return "N"; 8'h44: return "O"; 8'h4D: return "P";
            8'h15: return "Q"; 8'h2D: return "R"; 8'h1B: return "S"; 8'h2C: return "T";
            8'h3C: return "U"; 8'h2A: return "V"; 8'h1D: return "W"; 8'h22: return "X";
            8'h35: return "Y"; 8'h1A: return "Z";
            8'h45: return "0"; 8'h16: return "1"; 8'h1E: return "2"; 8'h26: return "3";
            8'h25: return "4"; 8'h2E: return "5"; 8'h36: return "6"; 8'h3D: return "7";
            8'h3E: return "8"; 8'h46: return "9";
            default: return 8'h00;
        endcase
    endfunction

    // Settings menu rows
    localparam logic [2:0] ROW_SPEED = 3'd0;
    localparam logic [2:0] ROW_SKIN  = 3'd1;
    localparam logic [2:0] ROW_KEY1  = 3'd2;     // rows 2..5 = lanes 1..4
    localparam logic [2:0] ROW_BACK  = 3'd6;
    localparam int         PREVIEW_Y = 330;      // preview note center
endpackage
