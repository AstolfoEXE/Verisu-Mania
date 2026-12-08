`timescale 1ns / 1ps

// Title, song select, countdown and pause screens.
// Uses text_line (N, sx, sy, x0, y0, chars, on).
module menu_renderer (
    input  logic [9:0]   x,
    input  logic [9:0]   y,
    input  logic         active_video,

    input  logic [2:0]   game_state,
    input  logic [1:0]   sel_song,
    input  logic [1:0]   sel_diff,
    input  logic [1:0]   countdown_sec,
    input  logic [63:0]  song_bpm_str,
    input  logic [63:0]  diff_str,

    output logic [11:0]  menu_rgb,
    output logic         menu_pixel_en
);

    localparam logic [2:0] ST_TITLE     = 3'd0;
    localparam logic [2:0] ST_SELECT    = 3'd1;
    localparam logic [2:0] ST_COUNTDOWN = 3'd3;
    localparam logic [2:0] ST_PAUSED    = 3'd6;
    localparam logic [2:0] ST_RESUME    = 3'd7;

    logic px_title, px_prompt;
    logic px_hdr, px_s0, px_s1, px_s2, px_diff, px_bpm, px_hint1, px_hint2, px_hint3;
    logic px_cd;
    logic px_pt, px_p1, px_p2;

    // --- TITLE SCREEN ---
    text_line #(.N(12), .SCALE(4)) u_title (
        .sx(x), .sy(y), .x0(10'd64), .y0(10'd160),
        .chars("VERISU MANIA"), .on(px_title)
    );

    text_line #(.N(20), .SCALE(2)) u_start_prompt (
        .sx(x), .sy(y), .x0(10'd160), .y0(10'd280),
        .chars("PRESS ENTER TO START"), .on(px_prompt)
    );

    // --- SONG SELECT SCREEN ---
    text_line #(.N(11), .SCALE(2)) u_sel_hdr (
        .sx(x), .sy(y), .x0(10'd232), .y0(10'd60),
        .chars("SELECT SONG"), .on(px_hdr)
    );

    text_line #(.N(24), .SCALE(2)) u_song0 (
        .sx(x), .sy(y), .x0(10'd160), .y0(10'd130),
        .chars(sel_song == 2'd0 ? "> EVERYTHING WILL FREEZE" : "  EVERYTHING WILL FREEZE"),
        .on(px_s0)
    );

    text_line #(.N(18), .SCALE(2)) u_song1 (
        .sx(x), .sy(y), .x0(10'd160), .y0(10'd170),
        .chars(sel_song == 2'd1 ? "> LAST REMOTE     " : "  LAST REMOTE     "),
        .on(px_s1)
    );

    text_line #(.N(18), .SCALE(2)) u_song2 (
        .sx(x), .sy(y), .x0(10'd160), .y0(10'd210),
        .chars(sel_song == 2'd2 ? "> HEAT ABNORMAL   " : "  HEAT ABNORMAL   "),
        .on(px_s2)
    );

    text_line #(.N(8), .SCALE(2)) u_diff_val (
        .sx(x), .sy(y), .x0(10'd192), .y0(10'd280),
        .chars(diff_str), .on(px_diff)
    );

    text_line #(.N(8), .SCALE(2)) u_bpm_val (
        .sx(x), .sy(y), .x0(10'd352), .y0(10'd280),
        .chars(song_bpm_str), .on(px_bpm)
    );

    text_line #(.N(20), .SCALE(1)) u_nav_hint1 (
        .sx(x), .sy(y), .x0(10'd240), .y0(10'd360),
        .chars("U/D: SONG  L/R: DIFF"), .on(px_hint1)
    );

    text_line #(.N(24), .SCALE(1)) u_nav_hint2 (
        .sx(x), .sy(y), .x0(10'd224), .y0(10'd380),
        .chars("ENTER: PLAY  C: SETTINGS"), .on(px_hint2)
    );

    text_line #(.N(9), .SCALE(1)) u_nav_hint3 (
        .sx(x), .sy(y), .x0(10'd284), .y0(10'd400),
        .chars("ESC: BACK"), .on(px_hint3)
    );

    // --- COUNTDOWN OVERLAY (start and resume) ---
    logic [7:0] cd_char;
    always_comb begin
        case (countdown_sec)
            2'd3:    cd_char = "3";
            2'd2:    cd_char = "2";
            2'd1:    cd_char = "1";
            default: cd_char = " ";
        endcase
    end

    text_line #(.N(1), .SCALE(4)) u_cd_digit (
        .sx(x), .sy(y), .x0(10'd304), .y0(10'd200),
        .chars(cd_char), .on(px_cd)
    );

    // --- PAUSE PANEL ---
    // text_line needs a power-of-two scale: 6 chars * 8 * 4 = 192 px wide, centered on x = 320
    text_line #(.N(6), .SCALE(4)) u_pause_title (
        .sx(x), .sy(y), .x0(10'd224), .y0(10'd170),
        .chars("PAUSED"), .on(px_pt)
    );

    text_line #(.N(20), .SCALE(2)) u_pause_l1 (
        .sx(x), .sy(y), .x0(10'd160), .y0(10'd240),
        .chars("ENTER/ESC: CONTINUE"), .on(px_p1)
    );

    text_line #(.N(18), .SCALE(2)) u_pause_l2 (
        .sx(x), .sy(y), .x0(10'd176), .y0(10'd280),
        .chars("BKSP: QUIT TO MENU"), .on(px_p2)
    );

    // --- COLOR SELECTION ---
    logic [11:0] diff_color;
    always_comb begin
        case (sel_diff)
            2'd0:    diff_color = 12'h4F4; // Green (Easy)
            2'd1:    diff_color = 12'hFF4; // Yellow (Normal)
            2'd2:    diff_color = 12'hF44; // Red (Hard)
            default: diff_color = 12'hFFF;
        endcase
    end

    wire in_pause_box = (x >= 10'd140) && (x <= 10'd500) && (y >= 10'd150) && (y <= 10'd330);

    always_comb begin
        menu_pixel_en = 1'b0;
        menu_rgb      = 12'h112; // Dark navy background

        if (!active_video) begin
            menu_rgb = 12'h000;
        end else if (game_state == ST_TITLE) begin
            menu_pixel_en = 1'b1;
            if (px_title)       menu_rgb = 12'h4DF;
            else if (px_prompt) menu_rgb = 12'hFFF;
        end else if (game_state == ST_SELECT) begin
            menu_pixel_en = 1'b1;
            if ((sel_song == 2'd0 && y >= 126 && y <= 150 && x >= 150 && x <= 560) ||
                (sel_song == 2'd1 && y >= 166 && y <= 190 && x >= 150 && x <= 560) ||
                (sel_song == 2'd2 && y >= 206 && y <= 230 && x >= 150 && x <= 560)) begin
                menu_rgb = 12'h235;
            end

            if (px_hdr)                       menu_rgb = 12'h4DF;
            else if (px_s0 || px_s1 || px_s2) menu_rgb = 12'hFFF;
            else if (px_diff)                 menu_rgb = diff_color;
            else if (px_bpm)                  menu_rgb = 12'hAAA;
            else if (px_hint1 || px_hint2 || px_hint3) menu_rgb = 12'h88A;
        end else if (game_state == ST_COUNTDOWN || game_state == ST_RESUME) begin
            if (px_cd) begin
                menu_pixel_en = 1'b1;
                menu_rgb      = 12'hFF0;
            end
        end else if (game_state == ST_PAUSED) begin
            if (in_pause_box) begin
                menu_pixel_en = 1'b1;
                if (px_pt)                menu_rgb = 12'hFF4;
                else if (px_p1 || px_p2)  menu_rgb = 12'hFFF;
            end
        end
    end

endmodule
