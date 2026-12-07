// Text panel of the settings screen. One text_line is shared by all rows:
// sy selects which string and position it draws.
module settings_renderer
    import pulse4_pkg::*;
(
    input  logic [9:0]  sx,
    input  logic [9:0]  sy,
    input  logic [2:0]  menu_row,
    input  logic [4:0]  speed_level,
    input  logic [1:0]  skin,
    input  logic [31:0] keybinds,
    input  logic        waiting_key,
    input  logic        rejected,
    output logic        panel,       // pixel belongs to the menu panel
    output logic        on,          // pixel is lit text
    output logic [11:0] rgb
);
    localparam int N       = 16;                 // characters per row, 16 px each
    localparam int TEXT_X  = 320 - N*8;
    localparam int PANEL_Y = 32;
    localparam int PANEL_H = 256;
    localparam int TITLE_Y = 40;
    localparam int ROW0_Y  = 76;
    localparam int ROW_H   = 24;
    localparam int HINT_Y  = 260;

    logic [8*N-1:0] chars;
    logic [9:0]     y0;
    logic [7:0]     tens, ones, key, spd_v;
    logic [8*7-1:0] skin_name;

    always_comb begin
        // speed is shown as 1 .. 20
        spd_v = 8'(speed_level) + 8'd1;
        tens  = (spd_v >= 8'd20) ? "2" : (spd_v >= 8'd10) ? "1" : " ";
        ones  = "0" + ((spd_v >= 8'd20) ? (spd_v - 8'd20) :
                       (spd_v >= 8'd10) ? (spd_v - 8'd10) : spd_v);

        case (skin)
            SKIN_BAR:    skin_name = "BAR    ";
            SKIN_CIRCLE: skin_name = "CIRCLE ";
            SKIN_ARROW:  skin_name = "ARROW  ";
            default:     skin_name = "DIAMOND";
        endcase

        y0    = 10'(TITLE_Y);
        chars = "    SETTINGS    ";
        rgb   = 12'hFFF;
        key   = 8'h20;

        for (int r = 0; r <= int'(ROW_BACK); r++) begin
            if (int'(sy) >= ROW0_Y + r*ROW_H && int'(sy) < ROW0_Y + (r+1)*ROW_H) begin
                y0  = 10'(ROW0_Y + r*ROW_H);
                rgb = (menu_row == 3'(r)) ? 12'hFE4 : 12'h99A;
                case (3'(r))
                    ROW_SPEED: chars = {" SPEED   < ", tens, ones, " > "};
                    ROW_SKIN:  chars = {" SKIN    ", skin_name};
                    ROW_BACK:  chars = " BACK           ";
                    default: begin
                        key = key_char(keybinds[8*(r - int'(ROW_KEY1)) +: 8]);
                        chars = {" LANE ", 8'("1" + r - int'(ROW_KEY1)), " KEY   ", key, " "};
                    end
                endcase
                if (menu_row == 3'(r)) chars[8*(N-1) +: 8] = ">";
            end
        end

        if (int'(sy) >= HINT_Y) begin
            y0    = 10'(HINT_Y);
            rgb   = rejected ? 12'hF55 : 12'h6F8;
            chars = rejected    ? " TRY OTHER KEY  " :
                    waiting_key ? "  PRESS A KEY   " : "                ";
        end

        panel = (sx >= FIELD_X) && (sx < FIELD_X + 4*LANE_W) &&
                (sy >= PANEL_Y) && (sy < PANEL_Y + PANEL_H + 4);
    end

    text_line #(.N(N), .SCALE(2)) line (
        .sx(sx), .sy(sy), .x0(10'(TEXT_X)), .y0(y0), .chars(chars), .on(on)
    );
endmodule
