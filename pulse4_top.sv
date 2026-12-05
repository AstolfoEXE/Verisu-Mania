// Verisu Mania - top level
// Phase 3 scoring carried on top of the phase 5 settings work: score, combo,
// HUD panel and the results screen live in the 100 MHz domain, opening the
// settings screen stops the song, and the settings panel sits above the
// results screen in the display mix.

module pulse4_top
    import pulse4_pkg::*;
    import shape_pkg::*;
#(
    parameter int PREROLL_MS     = 3000,
    parameter int TEST_NOTE_TIME = 3000,    // the test note reaches the line here
    parameter int SONG_END_MS    = 12000    // end of the placeholder song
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
    output logic [15:0] LED
);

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

    // ---------- Settings (100 MHz domain) ----------
    logic bu, bd, bl, br, bc;
    button_conditioner b_u (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNU), .pulse(bu));
    button_conditioner b_d (.clk(CLK100MHZ), .rst(rst_game), .btn(BTND), .pulse(bd));
    button_conditioner b_l (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNL), .pulse(bl));
    button_conditioner b_r (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNR), .pulse(br));
    button_conditioner b_c (.clk(CLK100MHZ), .rst(rst_game), .btn(BTNC), .pulse(bc));

    logic       in_settings, waiting_key, rejected;
    logic [2:0] menu_row, speed_level;
    logic [1:0] skin;

    // rst_game is power-on only, so settings survive song restarts
    settings_store settings (
        .clk(CLK100MHZ), .rst(rst_game),
        .btn_up(bu), .btn_down(bd), .btn_left(bl), .btn_right(br), .btn_center(bc),
        .ev_valid(ev_valid), .ev_code(ev_code),
        .ev_ext(ev_ext), .ev_break(ev_break),
        .open(in_settings), .menu_row(menu_row),
        .speed_level(speed_level), .skin(skin), .keybinds(keybinds),
        .waiting_key(waiting_key), .rejected(rejected)
    );

    // Enter starts or restarts a run, but never while the settings screen is open
    wire song_start = enter_press && !in_settings;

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

    // ---------- Song timeline ----------
    logic playing = 1'b0;
    always_ff @(posedge CLK100MHZ) begin
        if      (in_settings) playing <= 1'b0;     // opening settings stops the song
        else if (song_start)  playing <= 1'b1;
    end

    logic signed [31:0] song_time;
    logic               song_zero;

    song_timer #(.PREROLL_MS(PREROLL_MS)) timer (
        .clk(CLK100MHZ), .reset(rst_game || in_settings),
        .start(song_start), .running(playing),
        .tick_ms(), .song_zero(song_zero), .song_time_ms(song_time)
    );

    // ---------- End of song ----------
    logic results_active = 1'b0;
    logic results_d      = 1'b0;

    always_ff @(posedge CLK100MHZ) begin
        if (rst_game || song_start || in_settings)
            results_active <= 1'b0;
        else if (song_time >= $signed(32'(SONG_END_MS)))
            results_active <= 1'b1;
    end

    always_ff @(posedge CLK100MHZ) results_d <= results_active;
    wire results_rise = results_active && !results_d;

    // A run is live only while the song plays, before the results screen, and
    // with the settings screen closed.
    wire run_live = playing && !results_active && !in_settings;

    // ---------- Note position ----------
    logic               nv;
    logic [1:0]         nl;
    logic signed [10:0] ny;

    single_note_scheduler #(.NOTE_TIME_MS(TEST_NOTE_TIME)) note_sched (
        .clk(CLK100MHZ), .song_time_ms(song_time), .speed_level(speed_level),
        .note_visible(nv), .note_lane(nl), .note_y(ny)
    );

    // ---------- Judgment (100 MHz domain) ----------
    logic               note_active = 1'b0;
    logic               hit_done    = 1'b0;
    logic               judge_valid;
    logic [1:0]         judge;
    logic signed [15:0] error_ms;

    // Presses only count during a live run
    wire [3:0] lane_press_g = lane_press & {4{run_live}};

    lane_judge judge0 (
        .clk(CLK100MHZ), .rst(rst_game),
        .song_time_ms(song_time),
        .note_valid(note_active),
        .note_time_ms(32'(TEST_NOTE_TIME)),
        .press(lane_press_g[0]),
        .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms)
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
        end else if (judge_valid) begin
            note_active <= 1'b0;
            if (judge != 2'd3) hit_done <= 1'b1;   // a hit removes the note
        end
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
        logic [2:0]  speed_level;
        logic [1:0]  skin;
        logic        in_settings;
        logic [2:0]  menu_row;
        logic        waiting_key;
        logic        rejected;
        logic [1:0]  last_judge;
        logic        note_visible;
        logic [1:0]  note_lane;
        logic [10:0] note_y;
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
        view_src.note_visible   = nv && !hit_done;
        view_src.note_lane      = nl;
        view_src.note_y         = ny;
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

    // In settings, the note renderer draws a preview note in every lane
    wire       in_field = (sx >= FIELD_X) && (sx < FIELD_X + 4*LANE_W);
    logic [1:0] sx_lane;
    always_comb begin
        sx_lane = 2'd0;
        if      (sx >= FIELD_X + 3*LANE_W) sx_lane = 2'd3;
        else if (sx >= FIELD_X + 2*LANE_W) sx_lane = 2'd2;
        else if (sx >= FIELD_X +   LANE_W) sx_lane = 2'd1;
    end

    // ---------- Note drawing ----------
    logic        note_on;
    logic [2:0]  note_alpha;
    logic [11:0] note_rgb;

    note_renderer note_r (
        .de(de), .sx(sx), .sy(sy),
        .note_visible(settings_pix ? in_field : view_pix.note_visible),
        .note_lane(settings_pix ? sx_lane : view_pix.note_lane),
        .note_y(settings_pix ? 11'(PREVIEW_Y) : view_pix.note_y),
        .skin(view_pix.skin),
        .note_on(note_on), .note_alpha(note_alpha), .note_rgb(note_rgb)
    );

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
    // settings > results > HUD > judge text > note (blended) > playfield
    wire [11:0] pf_rgb   = {pf_r, pf_g, pf_b};
    wire [11:0] game_rgb = blend12(note_rgb, pf_rgb, int'(note_alpha));
    wire        menu_vis = de && settings_pix && menu_panel;
    wire        res_vis  = de && res_pix && !settings_pix && res_on;
    wire        hud_win  = hud_vis && hud_on;

    wire [11:0] out_rgb  = menu_vis ? (menu_on ? menu_rgb : 12'h000)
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
