// Verisu Mania - top level
// Phase 3: score, combo, HUD panel and results screen.
//
// One hard-coded test note is still used (the chart player arrives in phase 2b),
// so the whole scoring path can be checked end to end: hit it, walk away from the
// keyboard, and the results screen appears when song time passes SONG_END_MS.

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

    output logic [3:0]  VGA_R,
    output logic [3:0]  VGA_G,
    output logic [3:0]  VGA_B,
    output logic        VGA_HS,
    output logic        VGA_VS,
    output logic [15:0] LED
);

    localparam logic [1:0] SKIN = SKIN_CIRCLE;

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

    keyboard_input kb (
        .clk(CLK100MHZ), .rst(rst_game),
        .ps2_clk(PS2_CLK), .ps2_data(PS2_DATA),
        .lane_down(lane_down), .lane_press(lane_press),
        .enter_down(enter_down), .enter_press(enter_press),
        .rx_error(kb_error)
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

    // ---------- Song timeline ----------
    logic playing = 1'b0;
    always_ff @(posedge CLK100MHZ) if (enter_press) playing <= 1'b1;

    logic signed [31:0] song_time;
    logic               song_zero;

    song_timer #(.PREROLL_MS(PREROLL_MS)) timer (
        .clk(CLK100MHZ), .reset(rst_game),
        .start(enter_press), .running(playing),
        .tick_ms(), .song_zero(song_zero), .song_time_ms(song_time)
    );

    // ---------- End of song ----------
    logic results_active = 1'b0;
    logic results_d      = 1'b0;

    always_ff @(posedge CLK100MHZ) begin
        if (rst_game || enter_press) results_active <= 1'b0;
        else if (song_time >= $signed(32'(SONG_END_MS))) results_active <= 1'b1;
    end

    always_ff @(posedge CLK100MHZ) results_d <= results_active;
    wire results_rise = results_active && !results_d;

    // ---------- Note position ----------
    logic               nv;
    logic [1:0]         nl;
    logic signed [10:0] ny;

    single_note_scheduler #(.NOTE_TIME_MS(TEST_NOTE_TIME)) note_sched (
        .clk(CLK100MHZ), .song_time_ms(song_time),
        .note_visible(nv), .note_lane(nl), .note_y(ny)
    );

    // ---------- Judgment ----------
    // Presses only count while the song plays and before the results screen.
    wire [3:0] lane_press_g = lane_press & {4{playing && !results_active}};

    logic               note_active = 1'b0;
    logic               hit_done    = 1'b0;
    logic               judge_valid;
    logic [1:0]         judge;
    logic signed [15:0] error_ms;

    lane_judge judge0 (
        .clk(CLK100MHZ), .rst(rst_game),
        .song_time_ms(song_time),
        .note_valid(note_active),
        .note_time_ms(32'(TEST_NOTE_TIME)),
        .press(lane_press_g[0]),
        .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms)
    );

    // Armed at song start, cleared when the note is resolved or the song ends.
    always_ff @(posedge CLK100MHZ) begin
        if (rst_game || enter_press) begin
            note_active <= 1'b1;
            hit_done    <= 1'b0;
        end else if (results_active) begin
            note_active <= 1'b0;
        end else if (judge_valid) begin
            note_active <= 1'b0;
            if (judge != 2'd3) hit_done <= 1'b1;   // a hit removes the note
        end
    end

    // ---------- Score and combo ----------
    logic [23:0] score;
    logic [13:0] combo, max_combo, cnt_p, cnt_g, cnt_m;
    logic [31:0] acc_num, acc_den;

    score_combo sc (
        .clk(CLK100MHZ), .rst(rst_game), .clear(enter_press),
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
        if (rst_game || enter_press)        percent <= 7'd0;
        else if (div_done)                  percent <= (div_quot > 32'd100) ? 7'd100 : div_quot[6:0];
    end

    logic [2:0] grade;

    always_comb begin
        if      (percent >= 7'd95) grade = 3'd4;   // S
        else if (percent >= 7'd90) grade = 3'd3;   // A
        else if (percent >= 7'd80) grade = 3'd2;   // B
        else if (percent >= 7'd70) grade = 3'd1;   // C
        else                       grade = 3'd0;   // D
    end

    // Last result, held until the next start (0 = none)
    logic [1:0] last_judge = 2'd0;

    always_ff @(posedge CLK100MHZ) begin
        if (enter_press)      last_judge <= 2'd0;
        else if (judge_valid) last_judge <= judge;
    end

    // ---------- Snapshot into the pixel domain ----------
    logic [127:0] view_pix;

    snapshot_cdc #(.W(128)) view_cdc (
        .clk_src(CLK100MHZ),
        .src_data({score, combo, max_combo, cnt_p, cnt_g, cnt_m,
                   percent, grade, results_active,
                   nv && !hit_done, nl, ny, last_judge, 7'b0}),
        .clk_dst(clk_pix),
        .dst_data(view_pix)
    );

    wire [23:0]        score_pix = view_pix[127:104];
    wire [13:0]        combo_pix = view_pix[103:90];
    wire [13:0]        max_pix   = view_pix[89:76];
    wire [13:0]        cp_pix    = view_pix[75:62];
    wire [13:0]        cg_pix    = view_pix[61:48];
    wire [13:0]        cm_pix    = view_pix[47:34];
    wire [6:0]         pct_pix   = view_pix[33:27];
    wire [2:0]         grade_pix = view_pix[26:24];
    wire               res_pix   = view_pix[23];
    wire               nvis_pix  = view_pix[22];
    wire [1:0]         nlane_pix = view_pix[21:20];
    wire signed [10:0] ny_pix    = view_pix[19:9];
    wire [1:0]         judge_pix = view_pix[8:7];

    // ---------- Note drawing ----------
    logic        note_on;
    logic [2:0]  note_alpha;
    logic [11:0] note_rgb;

    note_renderer note_r (
        .de(de), .sx(sx), .sy(sy),
        .note_visible(nvis_pix && !res_pix),
        .note_lane(nlane_pix),
        .note_y(ny_pix),
        .skin(SKIN),
        .note_on(note_on), .note_alpha(note_alpha), .note_rgb(note_rgb)
    );

    // ---------- Playfield ----------
    logic [3:0] pf_r, pf_g, pf_b;

    playfield_renderer playfield (
        .de(de), .sx(sx), .sy(sy),
        .lane_down(lane_pix),
        .skin(SKIN),
        .red(pf_r), .green(pf_g), .blue(pf_b)
    );

    // ---------- Judgment text (right margin) ----------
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

    localparam logic [31:0] KEY_CHARS = "DFJK";
    for (genvar k = 0; k < 4; k++) begin : g_keylabel
        text_line #(.N(1), .SCALE(2)) lbl (
            .sx(sx), .sy(sy),
            .x0(10'(FIELD_X + k*LANE_W + 32)), .y0(10'd464),
            .chars(KEY_CHARS[8*(3-k) +: 8]), .on(key_on[k])
        );
    end

    wire jp_on = jp_raw && (judge_pix == 2'd1);
    wire jg_on = jg_raw && (judge_pix == 2'd2);
    wire jm_on = jm_raw && (judge_pix == 2'd3);

    logic [11:0] text_rgb;

    always_comb begin
        text_rgb = 12'hFFF;
        if      (|key_on) text_rgb = 12'hAAA;
        else if (jp_on)   text_rgb = 12'hFE4;
        else if (jg_on)   text_rgb = 12'h6F8;
        else if (jm_on)   text_rgb = 12'hF55;
    end

    wire text_on = de && !res_pix && ((|key_on) || jp_on || jg_on || jm_on);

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

    // ---------- Mixing ----------
    // results > HUD > judge text > note (blended) > playfield
    wire [11:0] pf_rgb   = {pf_r, pf_g, pf_b};
    wire [11:0] game_rgb = blend12(note_rgb, pf_rgb, int'(note_alpha));
    wire [11:0] text_mix = text_on ? text_rgb : game_rgb;
    wire [11:0] hud_mix  = (hud_on && !res_pix) ? hud_rgb : text_mix;
    wire [11:0] out_rgb  = res_on ? res_rgb : hud_mix;

    always_ff @(posedge clk_pix) begin
        VGA_HS <= hsync;
        VGA_VS <= vsync;
        {VGA_R, VGA_G, VGA_B} <= out_rgb;
    end

    // ---------- Debug LEDs ----------
    wire signed [15:0] abs_err = error_ms[15] ? -error_ms : error_ms;

    assign LED[3:0]  = lane_down;
    assign LED[4]    = enter_down;
    assign LED[5]    = (last_judge == 2'd1);   // Perfect
    assign LED[6]    = (last_judge == 2'd2);   // Good
    assign LED[7]    = (last_judge == 2'd3);   // Miss
    assign LED[15:8] = (abs_err > 16'd255) ? 8'hFF : abs_err[7:0];

endmodule
