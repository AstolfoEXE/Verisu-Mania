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

    // Scroll speed: level 0 (slow) .. 19 (fast), shown as 1 .. 20 in the menu.
    // Level 4 (shown as 5) is the default, 2000 ms from the top to the hit line.
    localparam int         SPEED_LEVELS  = 20;
    localparam logic [4:0] SPEED_DEFAULT = 5'd4;
    function automatic int approach_ms(input logic [4:0] level);
        case (level)
            5'd0:    return 3000;
            5'd1:    return 2700;
            5'd2:    return 2450;
            5'd3:    return 2200;
            5'd4:    return 2000;
            5'd5:    return 1800;
            5'd6:    return 1650;
            5'd7:    return 1500;
            5'd8:    return 1350;
            5'd9:    return 1200;
            5'd10:   return 1100;
            5'd11:   return 1000;
            5'd12:   return 900;
            5'd13:   return 820;
            5'd14:   return 740;
            5'd15:   return 670;
            5'd16:   return 610;
            5'd17:   return 550;
            5'd18:   return 500;
            default: return 450;
        endcase
    endfunction

    // Q16 pixels per ms for one approach time. Every branch is a constant, so
    // no divider is built.
    localparam int SPD_TRAVEL = HIT_C + NOTE_H/2;   // spawn center = -NOTE_H/2
    function automatic int spd_q16_t(input int t);
        return (SPD_TRAVEL*65536 + t/2) / t;
    endfunction
    function automatic int spd_q16(input logic [4:0] level);
        case (level)
            5'd0:    return spd_q16_t(approach_ms(5'd0));
            5'd1:    return spd_q16_t(approach_ms(5'd1));
            5'd2:    return spd_q16_t(approach_ms(5'd2));
            5'd3:    return spd_q16_t(approach_ms(5'd3));
            5'd4:    return spd_q16_t(approach_ms(5'd4));
            5'd5:    return spd_q16_t(approach_ms(5'd5));
            5'd6:    return spd_q16_t(approach_ms(5'd6));
            5'd7:    return spd_q16_t(approach_ms(5'd7));
            5'd8:    return spd_q16_t(approach_ms(5'd8));
            5'd9:    return spd_q16_t(approach_ms(5'd9));
            5'd10:   return spd_q16_t(approach_ms(5'd10));
            5'd11:   return spd_q16_t(approach_ms(5'd11));
            5'd12:   return spd_q16_t(approach_ms(5'd12));
            5'd13:   return spd_q16_t(approach_ms(5'd13));
            5'd14:   return spd_q16_t(approach_ms(5'd14));
            5'd15:   return spd_q16_t(approach_ms(5'd15));
            5'd16:   return spd_q16_t(approach_ms(5'd16));
            5'd17:   return spd_q16_t(approach_ms(5'd17));
            5'd18:   return spd_q16_t(approach_ms(5'd18));
            default: return spd_q16_t(approach_ms(5'd19));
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
