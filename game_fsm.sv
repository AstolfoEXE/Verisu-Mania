`timescale 1ns / 1ps

module game_fsm #(
    parameter int CLK_HZ       = 100_000_000,
    parameter int COUNTDOWN_MS = 3000       // start countdown and resume countdown
)(
    input  logic        clk,
    input  logic        rst,

    // Single-cycle pulse inputs (synchronized to 100 MHz)
    input  logic        btn_up_p,
    input  logic        btn_down_p,
    input  logic        btn_left_p,
    input  logic        btn_right_p,
    input  logic        btn_enter_p,     // BTNC or Keyboard Enter pulse
    input  logic        btn_settings_p,  // Reserved hook for Phase 5
    input  logic        btn_pause_p,     // Esc: pause / resume / back
    input  logic        btn_back_p,      // Backspace: quit to menu / back
    input  logic        song_finished,   // High when song_time_ms >= song_len_ms

    // Game state & selections
    output logic [2:0]  state,
    output logic [1:0]  sel_song,        // 0..2 (3 built-in songs)
    output logic [1:0]  sel_diff,        // 0: Easy, 1: Normal, 2: Hard
    output logic [1:0]  countdown_sec,   // 3, 2, 1 during ST_COUNTDOWN / ST_RESUME

    // Datapath control signals
    output logic        timer_rst,       // Resets song_timer, chart players, and score
    output logic        playing          // Enables song_timer and hit judgment
);

    localparam logic [2:0] ST_TITLE     = 3'd0;
    localparam logic [2:0] ST_SELECT    = 3'd1;
    localparam logic [2:0] ST_SETTINGS  = 3'd2;
    localparam logic [2:0] ST_COUNTDOWN = 3'd3;
    localparam logic [2:0] ST_PLAYING   = 3'd4;
    localparam logic [2:0] ST_RESULTS   = 3'd5;
    localparam logic [2:0] ST_PAUSED    = 3'd6;
    localparam logic [2:0] ST_RESUME    = 3'd7;   // countdown after a pause

    localparam int MS_TICKS = CLK_HZ / 1000;

    logic [2:0]  next_state;
    logic [16:0] ms_div;
    logic [11:0] cd_ms_cnt;

    wire counting = (state == ST_COUNTDOWN) || (state == ST_RESUME);

    always_ff @(posedge clk) begin
        if (rst) begin
            state     <= ST_TITLE;
            sel_song  <= 2'd0;
            sel_diff  <= 2'd1; // Default to Normal
            ms_div    <= '0;
            cd_ms_cnt <= '0;
        end else begin
            state <= next_state;

            // Song & Difficulty Navigation in ST_SELECT
            if (state == ST_SELECT) begin
                if (btn_up_p)
                    sel_song <= (sel_song == 2'd0) ? 2'd2 : (sel_song - 2'd1);
                else if (btn_down_p)
                    sel_song <= (sel_song == 2'd2) ? 2'd0 : (sel_song + 2'd1);

                if (btn_left_p)
                    sel_diff <= (sel_diff == 2'd0) ? 2'd2 : (sel_diff - 2'd1);
                else if (btn_right_p)
                    sel_diff <= (sel_diff == 2'd2) ? 2'd0 : (sel_diff + 2'd1);
            end

            // 3-second countdown timer (start and resume)
            if (counting) begin
                if (ms_div == MS_TICKS - 1) begin
                    ms_div <= '0;
                    if (cd_ms_cnt < COUNTDOWN_MS)
                        cd_ms_cnt <= cd_ms_cnt + 12'd1;
                end else begin
                    ms_div <= ms_div + 17'd1;
                end
            end else begin
                ms_div    <= '0;
                cd_ms_cnt <= '0;
            end
        end
    end

    // Countdown display digit (3 -> 2 -> 1)
    always_comb begin
        if (cd_ms_cnt < 12'd1000)      countdown_sec = 2'd3;
        else if (cd_ms_cnt < 12'd2000) countdown_sec = 2'd2;
        else                           countdown_sec = 2'd1;
    end

    // Next-State Combinational Logic
    always_comb begin
        next_state = state;
        case (state)
            ST_TITLE: begin
                if (btn_enter_p)
                    next_state = ST_SELECT;
            end

            ST_SELECT: begin
                if (btn_enter_p)
                    next_state = ST_COUNTDOWN;
                else if (btn_settings_p)
                    next_state = ST_SETTINGS;
                else if (btn_back_p || btn_pause_p)
                    next_state = ST_TITLE;
            end

            ST_SETTINGS: begin
                if (btn_enter_p)
                    next_state = ST_SELECT;
            end

            ST_COUNTDOWN: begin
                if (btn_back_p)
                    next_state = ST_SELECT;
                else if (cd_ms_cnt >= COUNTDOWN_MS)
                    next_state = ST_PLAYING;
            end

            ST_PLAYING: begin
                if (song_finished)
                    next_state = ST_RESULTS;
                else if (btn_pause_p)
                    next_state = ST_PAUSED;
            end

            ST_PAUSED: begin
                if (btn_enter_p || btn_pause_p)
                    next_state = ST_RESUME;
                else if (btn_back_p)
                    next_state = ST_SELECT;
            end

            ST_RESUME: begin
                if (btn_pause_p)
                    next_state = ST_PAUSED;
                else if (btn_back_p)
                    next_state = ST_SELECT;
                else if (cd_ms_cnt >= COUNTDOWN_MS)
                    next_state = ST_PLAYING;
            end

            ST_RESULTS: begin
                if (btn_enter_p || btn_back_p || btn_pause_p)
                    next_state = ST_SELECT;
            end

            default: next_state = ST_TITLE;
        endcase
    end

    // Datapath Control Outputs
    assign timer_rst = rst || (state == ST_SELECT) || (state == ST_COUNTDOWN);
    assign playing   = (state == ST_PLAYING);

endmodule
