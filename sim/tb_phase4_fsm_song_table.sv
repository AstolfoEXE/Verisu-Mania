`timescale 1ns / 1ps

module tb_phase4_fsm_song_table;

    localparam int SIM_CLK_HZ       = 10_000;
    localparam int SIM_COUNTDOWN_MS = 3000;
    localparam time CLK_PERIOD      = 10ns;

    localparam logic [2:0] ST_TITLE     = 3'd0;
    localparam logic [2:0] ST_SELECT    = 3'd1;
    localparam logic [2:0] ST_COUNTDOWN = 3'd3;
    localparam logic [2:0] ST_PLAYING   = 3'd4;
    localparam logic [2:0] ST_RESULTS   = 3'd5;

    logic         clk;
    logic         rst;
    logic         btn_up_p;
    logic         btn_down_p;
    logic         btn_left_p;
    logic         btn_right_p;
    logic         btn_enter_p;
    logic         btn_settings_p;
    logic         song_finished;

    logic [2:0]   state;
    logic [1:0]   sel_song;
    logic [1:0]   sel_diff;
    logic [1:0]   countdown_sec;
    logic         timer_rst;
    logic         playing;

    logic [15:0]  song_len_ms;
    logic [127:0] song_title;
    logic [63:0]  song_bpm_str;
    logic [63:0]  diff_str;
    logic [9:0]   base_addr [0:3];
    logic [9:0]   note_cnt  [0:3];

    int errors = 0;

    game_fsm #(
        .CLK_HZ      (SIM_CLK_HZ),
        .COUNTDOWN_MS(SIM_COUNTDOWN_MS)
    ) dut_fsm (
        .clk           (clk),
        .rst           (rst),
        .btn_up_p      (btn_up_p),
        .btn_down_p    (btn_down_p),
        .btn_left_p    (btn_left_p),
        .btn_right_p   (btn_right_p),
        .btn_enter_p   (btn_enter_p),
        .btn_settings_p(btn_settings_p),
        .song_finished (song_finished),
        .state         (state),
        .sel_song      (sel_song),
        .sel_diff      (sel_diff),
        .countdown_sec (countdown_sec),
        .timer_rst     (timer_rst),
        .playing       (playing)
    );

    song_table #(
        .ADDR_W(10)
    ) dut_table (
        .sel_song    (sel_song),
        .sel_diff    (sel_diff),
        .song_len_ms (song_len_ms),
        .song_title  (song_title),
        .song_bpm_str(song_bpm_str),
        .diff_str    (diff_str),
        .base_addr   (base_addr),
        .note_cnt    (note_cnt)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2) clk = ~clk;

    task automatic pulse_btn(ref logic btn_sig);
        begin
            @(negedge clk);
            btn_sig = 1'b1;
            @(negedge clk);
            btn_sig = 1'b0;
        end
    endtask

    task automatic wait_sim_ms(input int ms);
        begin
            repeat (ms * (SIM_CLK_HZ / 1000)) @(posedge clk);
        end
    endtask

    task automatic check(input bit cond, input string msg);
        begin
            if (!cond) begin
                $display("[FAIL] @ %0t: %s", $time, msg);
                errors++;
            end else begin
                $display("[PASS] %s", msg);
            end
        end
    endtask

    initial begin
        rst            = 1'b1;
        btn_up_p       = 1'b0;
        btn_down_p     = 1'b0;
        btn_left_p     = 1'b0;
        btn_right_p    = 1'b0;
        btn_enter_p    = 1'b0;
        btn_settings_p = 1'b0;
        song_finished  = 1'b0;

        repeat (5) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;
        @(posedge clk);

        check(state == ST_TITLE, "Reset enters ST_TITLE");
        check(playing == 1'b0,   "playing is 0 in ST_TITLE");

        pulse_btn(btn_enter_p);
        @(posedge clk);
        check(state == ST_SELECT, "Enter moves ST_TITLE -> ST_SELECT");

        pulse_btn(btn_up_p);
        @(posedge clk);
        check(sel_song == 2'd2, "btn_up wraps sel_song 0 -> 2");

        pulse_btn(btn_down_p);
        pulse_btn(btn_down_p);
        @(posedge clk);
        check(sel_song == 2'd1, "btn_down moves sel_song to 1");

        pulse_btn(btn_right_p);
        @(posedge clk);
        check(sel_diff == 2'd2, "btn_right moves sel_diff to 2 (Hard)");
        check(song_title == "CYBER DRIFT     ", "song_table title matches CYBER DRIFT");
        check(base_addr[0] == 10'd88 && note_cnt[0] == 10'd42, "song_table BRAM slice matches");

        pulse_btn(btn_enter_p);
        @(posedge clk);
        check(state == ST_COUNTDOWN, "Enter moves ST_SELECT -> ST_COUNTDOWN");
        check(countdown_sec == 2'd3, "Countdown starts at 3");

        wait_sim_ms(1100);
        check(countdown_sec == 2'd2, "Countdown updates to 2");

        wait_sim_ms(1000);
        check(countdown_sec == 2'd1, "Countdown updates to 1");

        wait_sim_ms(1000);
        check(state == ST_PLAYING && playing == 1'b1 && timer_rst == 1'b0, "Transitions to ST_PLAYING");

        repeat (20) @(posedge clk);
        @(negedge clk);
        song_finished = 1'b1;
        @(posedge clk);
        @(negedge clk);
        song_finished = 1'b0;
        @(posedge clk);
        check(state == ST_RESULTS && playing == 1'b0, "song_finished moves ST_PLAYING -> ST_RESULTS");

        pulse_btn(btn_enter_p);
        @(posedge clk);
        check(state == ST_SELECT && sel_song == 2'd1 && sel_diff == 2'd2, "Returns to ST_SELECT with selection preserved");

        $display("---------------------------------------");
        if (errors == 0)
            $display("ALL PHASE 4 TESTS PASSED!");
        else
            $display("FAILED with %0d error(s).", errors);
        $display("---------------------------------------");
        $finish;
    end

endmodule