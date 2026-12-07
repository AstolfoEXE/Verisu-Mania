// Verisu Mania - top level
// Title, song select, countdown, play, pause, results, settings.
//
// TEST_NOTE_TIME < 0 (the default) is the real game: game_fsm owns the screen
// flow and chart_engine plays the chart of the selected song and difficulty.
// A non-negative TEST_NOTE_TIME keeps the old short flow for the testbenches:
// Enter starts, BTNC opens settings, one test note on lane 0 at that time.
//
// Controls (game): Enter starts / confirms, buttons U/D choose the song,
// L/R the difficulty, BTNC opens settings from the select screen.
// Esc pauses while playing (Enter or Esc continues after a 3 s countdown),
// Backspace quits to the song select from the pause screen; Esc on the song
// select goes back to the title.
//
// Audio (game only, AUDIO_ENABLE = 1): the selected song is read from the QSPI
// flash as raw unsigned 8-bit mono 16 kHz samples and played on the audio jack
// from song time 0 until the song ends. Song n starts at 0x400000 + n * 0x400000.
// After a pause the audio restarts at the paused position (16 samples per ms).
//
// Display priority is settings > title/select/countdown/pause > results > HUD >
// judge text > note > playfield.

module pulse4_top
    import pulse4_pkg::*;
    import shape_pkg::*;
#(
    parameter int PREROLL_MS           = 3000,   // also the countdown length
    parameter int TEST_NOTE_TIME       = -1,     // -1: real game; >= 0: single test note
    parameter int SONG_END_MS          = 12000,  // test mode only
    parameter int SONG_LEN_OVERRIDE_MS = 0,      // game: 0 = song_table length, else this (simulation)
    parameter bit AUDIO_ENABLE         = 1'b1    // game: play the song audio from flash
) (
    input  logic        CLK100MHZ,
    input  logic        PS2_CLK,
    input  logic        PS2_DATA,
    input  logic        BTNC, BTNU, BTND, BTNL, BTNR,

    output logic [3:0]  VGA_R,
    output logic [3:0]  VGA_G,
    output logic [3:0]  VGA_B,
    output logic        VGA_HS,
    output logic        VGA_VS,
    output logic [15:0] LED,

    output logic        AUD_PWM,
    output logic        AUD_SD,
    output logic        QSPI_CSN,
    inout  wire  [3:0]  QSPI_DQ
);

    localparam bit USE_CHART = (TEST_NOTE_TIME < 0);
    localparam int SLOTS     = 12;             // on-screen notes tracked per lane

    // game_fsm states
    localparam logic [2:0] ST_TITLE     = 3'd0;
    localparam logic [2:0] ST_SELECT    = 3'd1;
    localparam logic [2:0] ST_COUNTDOWN = 3'd3;
    localparam logic [2:0] ST_PLAYING   = 3'd4;
    localparam logic [2:0] ST_RESULTS   = 3'd5;
    localparam logic [2:0] ST_PAUSED    = 3'd6;
    localparam logic [2:0] ST_RESUME    = 3'd7;

    // Screen flow signals, driven by the g_flow block below
    logic [2:0]  flow_state;
    logic [1:0]  sel_song, sel_diff, countdown_sec;
    logic        song_start;       // one clock: a new run begins
    logic        resume_go;        // one clock: play continues after a pause
    logic        timer_run, timer_clr;
    logic        playing;          // notes can be hit
    logic        results_active;
    logic        bc_set;           // BTNC pulse that reaches the settings screen
    logic [31:0] song_len_ms;
    logic [63:0] song_bpm_str, diff_str;

    logic signed [31:0] song_time;
    logic               song_zero;

    // ---------- Pixel clock ----------
    logic clk_pix, clk_locked;

    clk_wiz_vga clk_gen (
        .clk_in1  (CLK100MHZ),
        .clk_out1 (clk_pix),
        .reset    (1'b0),
        .locked   (clk_locked)
    );

    // ---------- Pixel-domain reset ----------
    logic [2:0] reset_pipe = 3'b111;
    wire        rst_pix = reset_pipe[2];

    always_ff @(posedge clk_pix or negedge clk_locked) begin
        if (!clk_locked) reset_pipe <= 3'b111;
        else             reset_pipe <= {reset_pipe[1:0], 1'b0};
    end

    // ---------- Game-domain reset (100 MHz) ----------
    logic [3:0] por = 4'hF;
    always_ff @(posedge CLK100MHZ) por <= {por[2:0], 1'b0};
    wire rst_game = por[3];

    // ---------- Keyboard (100 MHz domain) ----------
    logic [3:0] lane_down, lane_press;
    logic       enter_down, enter_press, kb_error;

    logic       ev_valid, ev_ext, ev_break;
    logic [7:0] ev_code;
    logic [31:0] keybinds;

    keyboard_input kb (
        .clk(CLK100MHZ), .rst(rst_game),
        .ps2_clk(PS2_CLK), .ps2_data(PS2_DATA),
        .keybinds(keybinds),
        .ev_valid(ev_valid), .ev_code(ev_code),
        .ev_ext(ev_ext), .ev_break(ev_break),
        .lane_down(lane_down), .lane_press(lane_press),
        .enter_down(enter_down), .enter_press(enter_press),
        .rx_error(kb_error)
    );

    // Esc (pause / back) and Backspace (quit): one pulse per key press, key
    // repeat is ignored until the key is released
    logic esc_p = 1'b0, bks_p = 1'b0;
    logic esc_hold = 1'b0, bks_hold = 1'b0;

    always_ff @(posedge CLK100MHZ) begin
        esc_p <= 1'b0;
        bks_p <= 1'b0;
        if (ev_valid && !ev_ext) begin
            if (ev_code == 8'h76) begin
                if (ev_break)         esc_hold <= 1'b0;
                else if (!esc_hold) begin
                    esc_hold <= 1'b1;
                    esc_p    <= 1'b1;
                end
            end
            if (ev_code == 8'h66) begin
                if (ev_break)         bks_hold <= 1'b0;
                else if (!bks_hold) begin
                    bks_hold <= 1'b1;
                    bks_p    <= 1'b1;
                end
            end
        end
    end

    // ---------- Buttons and settings (100 MHz domain) ----------
    logic bu, bd, bl, br, bc;
    button_conditioner b_u (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNU), .pulse(bu));
    button_conditioner b_d (.clk(CLK100MHZ), .rst(rst_game), .btn(BTND), .pulse(bd));
    button_conditioner b_l (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNL), .pulse(bl));
    button_conditioner b_r (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNR), .pulse(br));
    button_conditioner b_c (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNC), .pulse(bc));

    logic       in_settings, waiting_key, rejected;
    logic [2:0] menu_row;
    logic [4:0] speed_level;
    logic [1:0] skin;

    // rst_game is power-on only, so settings survive song restarts
    settings_store settings (
        .clk(CLK100MHZ), .rst(rst_game),
        .btn_up(bu), .btn_down(bd), .btn_left(bl), .btn_right(br), .btn_center(bc_set),
        .ev_valid(ev_valid), .ev_code(ev_code),
        .ev_ext(ev_ext), .ev_break(ev_break),
        .open(in_settings), .menu_row(menu_row),
        .speed_level(speed_level), .skin(skin), .keybinds(keybinds),
        .waiting_key(waiting_key), .rejected(rejected)
    );

    // ---------- Cross lane_down into the pixel domain ----------
    (* ASYNC_REG = "TRUE" *) logic [3:0] lane_meta, lane_pix;
    always_ff @(posedge clk_pix) begin
        lane_meta <= lane_down;
        lane_pix  <= lane_meta;
    end

    // ---------- Display timing ----------
    logic [9:0] sx, sy;
    logic       hsync, vsync, de;

    simple_480p timing (
        .clk_pix(clk_pix), .rst_pix(rst_pix),
        .sx(sx), .sy(sy), .hsync(hsync), .vsync(vsync), .de(de)
    );

    // ---------- Screen flow ----------
    if (USE_CHART) begin : g_flow
        logic [2:0]   st_d = 3'd0;
        logic         fsm_playing;
        logic [31:0]  tbl_len, len_ms;
        logic [127:0] title_unused;

        song_table #(.ADDR_W(10)) u_songs (
            .sel_song(sel_song), .sel_diff(sel_diff),
            .song_len_ms(tbl_len), .song_title(title_unused),
            .song_bpm_str(song_bpm_str), .diff_str(diff_str),
            .base_addr(), .note_cnt()
        );

        assign len_ms = (SONG_LEN_OVERRIDE_MS != 0) ? 32'(SONG_LEN_OVERRIDE_MS) : tbl_len;

        // The countdown lasts PREROLL_MS, so song_time reaches 0 when playing starts
        game_fsm #(.CLK_HZ(100_000_000), .COUNTDOWN_MS(PREROLL_MS)) fsm (
            .clk(CLK100MHZ), .rst(rst_game),
            .btn_up_p(bu && !in_settings), .btn_down_p(bd && !in_settings),
            .btn_left_p(bl && !in_settings), .btn_right_p(br && !in_settings),
            .btn_enter_p(enter_press && !in_settings),
            .btn_settings_p(1'b0),
            .btn_pause_p(esc_p && !in_settings),
            .btn_back_p(bks_p && !in_settings),
            .song_finished(song_time >= $signed(len_ms)),
            .state(flow_state), .sel_song(sel_song), .sel_diff(sel_diff),
            .countdown_sec(countdown_sec),
            .timer_rst(), .playing(fsm_playing)
        );

        always_ff @(posedge CLK100MHZ) st_d <= flow_state;

        assign song_start     = (flow_state == ST_COUNTDOWN) && (st_d != ST_COUNTDOWN);
        assign resume_go      = (flow_state == ST_PLAYING) && (st_d == ST_RESUME);
        assign timer_run      = (flow_state == ST_COUNTDOWN) || (flow_state == ST_PLAYING);
        assign timer_clr      = rst_game || (flow_state == ST_TITLE) || (flow_state == ST_SELECT);
        assign playing        = fsm_playing;
        assign results_active = (flow_state == ST_RESULTS);
        assign bc_set         = bc && (in_settings || flow_state == ST_SELECT);
        assign song_len_ms    = len_ms;
    end else begin : g_flow
        // Short test flow: Enter starts, BTNC opens settings, song ends at SONG_END_MS
        logic pl = 1'b0;
        logic ra = 1'b0;

        always_ff @(posedge CLK100MHZ) begin
            if      (in_settings) pl <= 1'b0;     // opening settings stops the song
            else if (song_start)  pl <= 1'b1;
        end

        always_ff @(posedge CLK100MHZ) begin
            if (rst_game || song_start || in_settings)
                ra <= 1'b0;
            else if (song_time >= $signed(32'(SONG_END_MS)))
                ra <= 1'b1;
        end

        assign song_start     = enter_press && !in_settings;
        assign resume_go      = 1'b0;
        assign timer_run      = pl;
        assign timer_clr      = rst_game || in_settings;
        assign playing        = pl;
        assign results_active = ra;
        assign bc_set         = bc;
        assign flow_state     = ST_PLAYING;
        assign sel_song       = 2'd0;
        assign sel_diff       = 2'd1;
        assign countdown_sec  = 2'd3;
        assign song_len_ms    = 32'd0;
        assign song_bpm_str   = "120 BPM ";
        assign diff_str       = "NORMAL  ";
    end

    // ---------- Song timeline ----------
    song_timer #(.PREROLL_MS(PREROLL_MS)) timer (
        .clk(CLK100MHZ), .reset(timer_clr),
        .start(song_start), .running(timer_run),
        .tick_ms(), .song_zero(song_zero), .song_time_ms(song_time)
    );

    // ---------- Song audio from the QSPI flash ----------
    if (USE_CHART && AUDIO_ENABLE) begin : g_audio
        // Song n starts at 0x400000 + n * 0x400000 (4 MiB each, up to about 4 minutes)
        wire [23:0] a_base = 24'h400000 + {sel_song, 22'd0};

        // 16 kHz sample tick
        logic [12:0] adiv  = 13'd0;
        logic        atick = 1'b0;
        always_ff @(posedge CLK100MHZ) begin
            atick <= 1'b0;
            if (adiv == 13'd6249) begin
                adiv  <= 13'd0;
                atick <= 1'b1;
            end else begin
                adiv <= adiv + 13'd1;
            end
        end

        logic [7:0]  fdata;
        logic        fbusy, fopen, mosi;
        logic        aud_on  = 1'b0;
        logic        start_p = 1'b0;
        logic        stop_p  = 1'b0;
        logic [23:0] a_addr  = 24'h400000;

        // Song time to a sample offset: 16 samples per millisecond
        wire [19:0] t_pos = song_time[31] ? 20'd0 : song_time[19:0];

        wire next_p = atick && aud_on && fopen && !fbusy;
        wire miso   = QSPI_DQ[1];

        assign QSPI_DQ[0]   = mosi;
        assign QSPI_DQ[1]   = 1'bz;
        assign QSPI_DQ[3:2] = 2'b11;       // WP# and HOLD# stay high in single-bit mode

        flash_audio_reader #(.DIV(2), .SIM(1'b0)) reader (
            .clk(CLK100MHZ), .rst(rst_game),
            .start(start_p), .addr(a_addr), .stop(stop_p), .next(next_p),
            .data(fdata), .busy(fbusy), .open_o(fopen),
            .qspi_csn(QSPI_CSN), .qspi_mosi(mosi), .qspi_miso(miso),
            .sck_sim()
        );

        // Start when the song clock reaches 0 or play continues after a pause,
        // stop when the clock stops (pause, results, back to the menu)
        always_ff @(posedge CLK100MHZ) begin
            start_p <= 1'b0;
            stop_p  <= 1'b0;
            if (rst_game) begin
                aud_on <= 1'b0;
            end else if (!aud_on) begin
                if ((song_zero && timer_run) || resume_go) begin
                    aud_on  <= 1'b1;
                    start_p <= 1'b1;
                    a_addr  <= a_base + {t_pos, 4'b0000};
                end
            end else if (!timer_run) begin
                aud_on <= 1'b0;
                stop_p <= 1'b1;
            end
        end

        wire [7:0] a_sample = (aud_on && fopen) ? fdata : 8'd128;

        pwm_audio pwm (.clk(CLK100MHZ), .sample(a_sample), .aud_pwm(AUD_PWM), .aud_sd(AUD_SD));
    end else begin : g_audio
        assign QSPI_CSN = 1'b1;
        assign QSPI_DQ  = 4'bzzzz;
        assign AUD_PWM  = 1'bz;
        assign AUD_SD   = 1'b0;
    end

    logic results_d = 1'b0;
    always_ff @(posedge CLK100MHZ) results_d <= results_active;
    wire results_rise = results_active && !results_d;

    // A run is live only while the song plays, before the results screen, and
    // with the settings screen closed.
    wire run_live = playing && !results_active && !in_settings;

    // Presses only count during a live run
    wire [3:0] lane_press_g = lane_press & {4{run_live}};

    // ---------- Notes and judgment (100 MHz domain) ----------
    // Both paths produce the same signals: a serialized judge event stream and
    // the on-screen note slots (lane l: bits [SLOTS*l +: SLOTS] of slot_valid).
    wire                       judge_valid;
    wire [1:0]                 judge;
    wire signed [15:0]         error_ms;
    wire [4*SLOTS-1:0]         slot_valid;
    wire [4*SLOTS*11-1:0]      slot_y;

    if (USE_CHART) begin : g_chart
        localparam int AWC = chart_data_pkg::ADDR_W;

        // Chart of the selected song: slot = song * 3 + difficulty
        logic [4*AWC-1:0] song_base, song_count;
        always_comb begin
            for (int l = 0; l < 4; l++) begin
                song_base [AWC*l +: AWC] = AWC'(chart_data_pkg::chart_base (int'(sel_song)*3 + int'(sel_diff), l));
                song_count[AWC*l +: AWC] = AWC'(chart_data_pkg::chart_count(int'(sel_song)*3 + int'(sel_diff), l));
            end
        end

        chart_engine #(.S(SLOTS), .MULTI(1'b1)) engine (
            .clk(CLK100MHZ), .rst(rst_game), .restart(song_start),
            .song_time_ms(song_time), .speed_level(speed_level),
            .press(lane_press_g),
            .song_base(song_base), .song_count(song_count),
            .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms),
            .slot_valid(slot_valid), .slot_y(slot_y)
        );
    end else begin : g_test
        logic               nv;
        logic [1:0]         nl;
        logic signed [10:0] ny;
        logic               note_active = 1'b0;
        logic               hit_done    = 1'b0;
        logic               jv;
        logic [1:0]         jj;
        logic signed [15:0] je;

        single_note_scheduler #(.NOTE_TIME_MS(TEST_NOTE_TIME)) note_sched (
            .clk(CLK100MHZ), .song_time_ms(song_time), .speed_level(speed_level),
            .note_visible(nv), .note_lane(nl), .note_y(ny)
        );

        lane_judge judge0 (
            .clk(CLK100MHZ), .rst(rst_game),
            .song_time_ms(song_time),
            .note_valid(note_active),
            .note_time_ms(32'(TEST_NOTE_TIME)),
            .press(lane_press_g[0]),
            .judge_valid(jv), .judge(jj), .error_ms(je)
        );

        // Armed at song start, cleared when the note is resolved, the song ends,
        // or the settings screen opens.
        always_ff @(posedge CLK100MHZ) begin
            if (rst_game || in_settings) begin
                note_active <= 1'b0;
                hit_done    <= 1'b0;
            end else if (song_start) begin
                note_active <= 1'b1;
                hit_done    <= 1'b0;
            end else if (results_active) begin
                note_active <= 1'b0;
            end else if (jv) begin
                note_active <= 1'b0;
                if (jj != 2'd3) hit_done <= 1'b1;   // a hit removes the note
            end
        end

        assign judge_valid = jv;
        assign judge       = jj;
        assign error_ms    = je;
        assign slot_valid  = {{(4*SLOTS-1){1'b0}}, nv && !hit_done};
        assign slot_y      = {{(4*SLOTS*11-11){1'b0}}, ny};
    end

    // Last result, held until the next start (0 = none)
    logic [1:0]         last_judge = 2'd0;
    logic signed [15:0] last_err   = '0;

    always_ff @(posedge CLK100MHZ) begin
        if (song_start || in_settings) last_judge <= 2'd0;
        else if (judge_valid) begin
            last_judge <= judge;
            last_err   <= error_ms;
        end
    end

    // ---------- Score and combo ----------
    logic [23:0] score;
    logic [13:0] combo, max_combo, cnt_p, cnt_g, cnt_m;
    logic [31:0] acc_num, acc_den;

    score_combo sc (
        .clk(CLK100MHZ), .rst(rst_game), .clear(song_start),
        .judge_valid(judge_valid), .judge(judge),
        .score(score), .combo(combo), .max_combo(max_combo),
        .cnt_p(cnt_p), .cnt_g(cnt_g), .cnt_m(cnt_m),
        .acc_num(acc_num), .acc_den(acc_den)
    );

    // ---------- Accuracy percentage (one division per song) ----------
    logic [31:0] div_quot, div_rem;
    logic        div_busy, div_done;

    div_u32 acc_div (
        .clk(CLK100MHZ), .rst(rst_game), .start(results_rise),
        .numer(acc_num * 32'd100), .denom(acc_den),
        .quot(div_quot), .rem(div_rem), .busy(div_busy), .done(div_done)
    );

    logic [6:0] percent;

    always_ff @(posedge CLK100MHZ) begin
        if (rst_game || song_start || in_settings) percent <= 7'd0;
        else if (div_done)                         percent <= (div_quot > 32'd100) ? 7'd100 : div_quot[6:0];
    end

    logic [2:0] grade;

    always_comb begin
        if      (percent >= 7'd95) grade = 3'd4;   // S
        else if (percent >= 7'd90) grade = 3'd3;   // A
        else if (percent >= 7'd80) grade = 3'd2;   // B
        else if (percent >= 7'd70) grade = 3'd1;   // C
        else                       grade = 3'd0;   // D
    end

    // ---------- Snapshot into the pixel domain ----------
    typedef struct packed {
        logic [23:0] score;
        logic [13:0] combo;
        logic [13:0] max_combo;
        logic [13:0] cnt_p;
        logic [13:0] cnt_g;
        logic [13:0] cnt_m;
        logic [6:0]  percent;
        logic [2:0]  grade;
        logic        results_active;
        logic [31:0] keybinds;
        logic [4:0]  speed_level;
        logic [1:0]  skin;
        logic        in_settings;
        logic [2:0]  menu_row;
        logic        waiting_key;
        logic        rejected;
        logic [1:0]  last_judge;
        logic [2:0]  flow_state;
        logic [1:0]  sel_song;
        logic [1:0]  sel_diff;
        logic [1:0]  countdown_sec;
        logic [63:0] bpm_str;
        logic [63:0] diff_str;
        logic [4*SLOTS-1:0]    slot_valid;
        logic [4*SLOTS*11-1:0] slot_y;
    } view_t;

    view_t view_src, view_pix;

    // Field by field, which every tool accepts for a packed struct
    always_comb begin
        view_src.score          = score;
        view_src.combo          = combo;
        view_src.max_combo      = max_combo;
        view_src.cnt_p          = cnt_p;
        view_src.cnt_g          = cnt_g;
        view_src.cnt_m          = cnt_m;
        view_src.percent        = percent;
        view_src.grade          = grade;
        view_src.results_active = results_active;
        view_src.keybinds       = keybinds;
        view_src.speed_level    = speed_level;
        view_src.skin           = skin;
        view_src.in_settings    = in_settings;
        view_src.menu_row       = menu_row;
        view_src.waiting_key    = waiting_key;
        view_src.rejected       = rejected;
        view_src.last_judge     = last_judge;
        view_src.flow_state     = flow_state;
        view_src.sel_song       = sel_song;
        view_src.sel_diff       = sel_diff;
        view_src.countdown_sec  = countdown_sec;
        view_src.bpm_str        = song_bpm_str;
        view_src.diff_str       = diff_str;
        view_src.slot_valid     = slot_valid;
        view_src.slot_y         = slot_y;
    end

    snapshot_cdc #(.W($bits(view_t))) view_cdc (
        .clk_src(CLK100MHZ), .src_data(view_src),
        .clk_dst(clk_pix),   .dst_data(view_pix)
    );

    wire [23:0] score_pix  = view_pix.score;
    wire [13:0] combo_pix  = view_pix.combo;
    wire [13:0] max_pix    = view_pix.max_combo;
    wire [13:0] cp_pix     = view_pix.cnt_p;
    wire [13:0] cg_pix     = view_pix.cnt_g;
    wire [13:0] cm_pix     = view_pix.cnt_m;
    wire [6:0]  pct_pix    = view_pix.percent;
    wire [2:0]  grade_pix  = view_pix.grade;
    wire        res_pix    = view_pix.results_active;
    wire [1:0]  judge_pix  = view_pix.last_judge;

    wire        settings_pix = view_pix.in_settings;
    wire        hud_vis      = !settings_pix && !res_pix;
    wire        text_vis     = !settings_pix && !res_pix;

    // In settings, a preview note is drawn in every lane
    wire       in_field = (sx >= FIELD_X) && (sx < FIELD_X + 4*LANE_W);
    logic [1:0] sx_lane;
    always_comb begin
        sx_lane = 2'd0;
        if      (sx >= FIELD_X + 3*LANE_W) sx_lane = 2'd3;
        else if (sx >= FIELD_X + 2*LANE_W) sx_lane = 2'd2;
        else if (sx >= FIELD_X +   LANE_W) sx_lane = 2'd1;
    end

    // ---------- Note drawing ----------
    // Gameplay notes: every slot of the lane under the pixel
    logic [2:0]  field_alpha;
    logic [11:0] field_rgb;

    note_field #(.S(SLOTS)) field (
        .de(de), .sx(sx), .sy(sy),
        .slot_valid(view_pix.slot_valid), .slot_y(view_pix.slot_y),
        .skin(view_pix.skin),
        .note_alpha(field_alpha), .note_rgb(field_rgb)
    );

    // Settings preview note
    logic        prev_on;
    logic [2:0]  prev_alpha;
    logic [11:0] prev_rgb;

    note_renderer note_r (
        .de(de), .sx(sx), .sy(sy),
        .note_visible(settings_pix && in_field),
        .note_lane(sx_lane),
        .note_y(11'(PREVIEW_Y)),
        .skin(view_pix.skin),
        .note_on(prev_on), .note_alpha(prev_alpha), .note_rgb(prev_rgb)
    );

    wire [2:0]  note_alpha = settings_pix ? prev_alpha : field_alpha;
    wire [11:0] note_rgb   = settings_pix ? prev_rgb   : field_rgb;

    // ---------- Playfield ----------
    logic [3:0] pf_r, pf_g, pf_b;

    playfield_renderer playfield (
        .de(de), .sx(sx), .sy(sy),
        .lane_down(lane_pix),
        .skin(view_pix.skin),
        .red(pf_r), .green(pf_g), .blue(pf_b)
    );

    // ---------- Text ----------
    logic jp_raw, jg_raw, jm_raw;
    logic [3:0] key_on;

    text_line #(.N(7), .SCALE(2)) perfect_t (
        .sx(sx), .sy(sy), .x0(10'd490), .y0(10'd200),
        .chars("PERFECT"), .on(jp_raw)
    );
    text_line #(.N(4), .SCALE(2)) good_t (
        .sx(sx), .sy(sy), .x0(10'd490), .y0(10'd200),
        .chars("GOOD"), .on(jg_raw)
    );
    text_line #(.N(4), .SCALE(2)) miss_t (
        .sx(sx), .sy(sy), .x0(10'd490), .y0(10'd200),
        .chars("MISS"), .on(jm_raw)
    );

    for (genvar k = 0; k < 4; k++) begin : g_keylabel
        text_line #(.N(1), .SCALE(2)) lbl (
            .sx(sx), .sy(sy),
            .x0(10'(FIELD_X + k*LANE_W + 32)), .y0(10'd464),
            .chars(key_char(view_pix.keybinds[8*k +: 8])), .on(key_on[k])
        );
    end

    // ---------- HUD: score and combo ----------
    logic        hud_on;
    logic [11:0] hud_rgb;

    hud_renderer hud (
        .de(de), .sx(sx), .sy(sy),
        .score(score_pix), .combo(combo_pix), .max_combo(max_pix),
        .hud_on(hud_on), .hud_rgb(hud_rgb)
    );

    // ---------- Results screen ----------
    logic        res_on;
    logic [11:0] res_rgb;

    results_renderer res (
        .de(de), .sx(sx), .sy(sy),
        .score(score_pix), .max_combo(max_pix),
        .cnt_p(cp_pix), .cnt_g(cg_pix), .cnt_m(cm_pix),
        .percent(pct_pix), .grade(grade_pix),
        .res_on(res_on), .res_rgb(res_rgb)
    );

    // ---------- Settings screen ----------
    logic        menu_panel, menu_on;
    logic [11:0] menu_rgb;

    settings_renderer menu (
        .sx(sx), .sy(sy),
        .menu_row(view_pix.menu_row), .speed_level(view_pix.speed_level),
        .skin(view_pix.skin), .keybinds(view_pix.keybinds),
        .waiting_key(view_pix.waiting_key), .rejected(view_pix.rejected),
        .panel(menu_panel), .on(menu_on), .rgb(menu_rgb)
    );

    // ---------- Title, song select, countdown and pause screens ----------
    logic        scr_en;
    logic [11:0] scr_rgb;

    menu_renderer title_scr (
        .x(sx), .y(sy), .active_video(de),
        .game_state(view_pix.flow_state),
        .sel_song(view_pix.sel_song), .sel_diff(view_pix.sel_diff),
        .countdown_sec(view_pix.countdown_sec),
        .song_bpm_str(view_pix.bpm_str), .diff_str(view_pix.diff_str),
        .menu_rgb(scr_rgb), .menu_pixel_en(scr_en)
    );

    wire jp_on = jp_raw && (judge_pix == 2'd1);
    wire jg_on = jg_raw && (judge_pix == 2'd2);
    wire jm_on = jm_raw && (judge_pix == 2'd3);

    wire text_on = de && text_vis && ((|key_on) || jp_on || jg_on || jm_on);

    logic [11:0] text_rgb;
    always_comb begin
        text_rgb = 12'hFFF;
        if      (|key_on) text_rgb = 12'hAAA;
        else if (jp_on)   text_rgb = 12'hFE4;
        else if (jg_on)   text_rgb = 12'h6F8;
        else if (jm_on)   text_rgb = 12'hF55;
    end

    // ---------- Mixing ----------
    // settings > title/select/countdown/pause > results > HUD > judge text > note > playfield
    wire [11:0] pf_rgb   = {pf_r, pf_g, pf_b};
    wire [11:0] game_rgb = blend12(note_rgb, pf_rgb, int'(note_alpha));
    wire        menu_vis = de && settings_pix && menu_panel;
    wire        scr_vis  = de && scr_en;
    wire        res_vis  = de && res_pix && !settings_pix && res_on;
    wire        hud_win  = hud_vis && hud_on;

    wire [11:0] out_rgb  = menu_vis ? (menu_on ? menu_rgb : 12'h000)
                         : scr_vis  ? scr_rgb
                         : res_vis  ? res_rgb
                         : hud_win  ? hud_rgb
                         : text_on  ? text_rgb
                         : game_rgb;

    always_ff @(posedge clk_pix) begin
        VGA_HS <= hsync;
        VGA_VS <= vsync;
        {VGA_R, VGA_G, VGA_B} <= out_rgb;
    end

    // ---------- Debug LEDs ----------
    wire [15:0] abs_last = last_err[15] ? -last_err : last_err;

    assign LED[3:0]  = lane_down;
    assign LED[4]    = enter_down;
    assign LED[5]    = (last_judge == 2'd1);   // Perfect
    assign LED[6]    = (last_judge == 2'd2);   // Good
    assign LED[7]    = (last_judge == 2'd3);   // Miss
    assign LED[15:8] = (abs_last > 16'd255) ? 8'hFF : abs_last[7:0];  // |error| in ms

endmodule
