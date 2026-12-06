`timescale 1ns / 1ps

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

    logic px_title, px_prompt;
    logic px_hdr, px_s0, px_s1, px_s2, px_diff, px_bpm, px_hint;
    logic px_cd;

    // --- TITLE SCREEN ---
    text_line #(.LEN(12), .SCALE(3)) u_title (
        .x(x), .y(y), .org_x(10'd176), .org_y(10'd160),
        .str("VERISU MANIA"), .pixel_on(px_title)
    );

    text_line #(.LEN(20), .SCALE(2)) u_start_prompt (
        .x(x), .y(y), .org_x(10'd160), .org_y(10'd280),
        .str("PRESS ENTER TO START"), .pixel_on(px_prompt)
    );

    // --- SONG SELECT SCREEN ---
    text_line #(.LEN(11), .SCALE(2)) u_sel_hdr (
        .x(x), .y(y), .org_x(10'd232), .org_y(10'd60),
        .str("SELECT SONG"), .pixel_on(px_hdr)
    );

    text_line #(.LEN(18), .SCALE(2)) u_song0 (
        .x(x), .y(y), .org_x(10'd160), .org_y(10'd130),
        .str(sel_song == 2'd0 ? "> TUTORIAL PULSE  " : "  TUTORIAL PULSE  "),
        .pixel_on(px_s0)
    );

    text_line #(.LEN(18), .SCALE(2)) u_song1 (
        .x(x), .y(y), .org_x(10'd160), .org_y(10'd170),
        .str(sel_song == 2'd1 ? "> CYBER DRIFT     " : "  CYBER DRIFT     "),
        .pixel_on(px_s1)
    );

    text_line #(.LEN(18), .SCALE(2)) u_song2 (
        .x(x), .y(y), .org_x(10'd160), .org_y(10'd210),
        .str(sel_song == 2'd2 ? "> OVERDRIVE       " : "  OVERDRIVE       "),
        .pixel_on(px_s2)
    );

    text_line #(.LEN(8), .SCALE(2)) u_diff_val (
        .x(x), .y(y), .org_x(10'd192), .org_y(10'd280),
        .str(diff_str), .pixel_on(px_diff)
    );

    text_line #(.LEN(8), .SCALE(2)) u_bpm_val (
        .x(x), .y(y), .org_x(10'd352), .org_y(10'd280),
        .str(song_bpm_str), .pixel_on(px_bpm)
    );

    text_line #(.LEN(26), .SCALE(1)) u_nav_hint (
        .x(x), .y(y), .org_x(10'd216), .org_y(10'd380),
        .str("U/D: SONG  L/R: DIFF  C: GO"), .pixel_on(px_hint)
    );

    // --- COUNTDOWN OVERLAY ---
    logic [7:0] cd_char;
    always_comb begin
        case (countdown_sec)
            2'd3:    cd_char = "3";
            2'd2:    cd_char = "2";
            2'd1:    cd_char = "1";
            default: cd_char = " ";
        endcase
    end

    text_line #(.LEN(1), .SCALE(4)) u_cd_digit (
        .x(x), .y(y), .org_x(10'd304), .org_y(10'd200),
        .str(cd_char), .pixel_on(px_cd)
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
            if ((sel_song == 2'd0 && y >= 126 && y <= 150 && x >= 150 && x <= 490) ||
                (sel_song == 2'd1 && y >= 166 && y <= 190 && x >= 150 && x <= 490) ||
                (sel_song == 2'd2 && y >= 206 && y <= 230 && x >= 150 && x <= 490)) begin
                menu_rgb = 12'h235;
            end

            if (px_hdr)                       menu_rgb = 12'h4DF;
            else if (px_s0 || px_s1 || px_s2) menu_rgb = 12'hFFF;
            else if (px_diff)                 menu_rgb = diff_color;
            else if (px_bpm)                  menu_rgb = 12'hAAA;
            else if (px_hint)                 menu_rgb = 12'h88A;
        end else if (game_state == ST_COUNTDOWN) begin
            if (px_cd) begin
                menu_pixel_en = 1'b1;
                menu_rgb      = 12'hFF0;
            end
        end
    end

endmodule