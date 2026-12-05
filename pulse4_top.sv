module pulse4_top
    import pulse4_pkg::*;
    import shape_pkg::*;
(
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

    // Enter is ignored while the settings screen is open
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

    // ---------- Song timeline and test note (100 MHz domain) ----------
    localparam int TEST_NOTE_TIME = 3000;

    logic playing = 1'b0;
    always_ff @(posedge CLK100MHZ) begin
        if      (in_settings) playing <= 1'b0;     // opening settings stops the song
        else if (song_start)  playing <= 1'b1;
    end

    logic signed [31:0] song_time;
    logic               song_zero;

    song_timer timer (
        .clk(CLK100MHZ), .reset(rst_game || in_settings),
        .start(song_start), .running(playing),
        .tick_ms(), .song_zero(song_zero), .song_time_ms(song_time)
    );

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

    lane_judge judge0 (
        .clk(CLK100MHZ), .rst(rst_game),
        .song_time_ms(song_time),
        .note_valid(note_active),
        .note_time_ms(32'(TEST_NOTE_TIME)),
        .press(lane_press[0]),
        .judge_valid(judge_valid), .judge(judge), .error_ms(error_ms)
    );

    always_ff @(posedge CLK100MHZ) begin
        if (in_settings) begin
            note_active <= 1'b0;
            hit_done    <= 1'b0;
        end else if (song_start) begin
            note_active <= 1'b1;
            hit_done    <= 1'b0;
        end else if (judge_valid) begin
            note_active <= 1'b0;
            if (judge != 2'd3) hit_done <= 1'b1;   // hit: remove the note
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

    // ---------- Snapshot into the pixel domain ----------
    typedef struct packed {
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
    assign view_src = '{keybinds, speed_level, skin, in_settings, menu_row,
                        waiting_key, rejected, last_judge, nv && !hit_done, nl, ny};

    snapshot_cdc #(.W($bits(view_t))) view_cdc (
        .clk_src(CLK100MHZ), .src_data(view_src),
        .clk_dst(clk_pix),   .dst_data(view_pix)
    );

    wire [1:0] judge_pix = view_pix.last_judge;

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
        .note_visible(view_pix.in_settings ? in_field : view_pix.note_visible),
        .note_lane(view_pix.in_settings ? sx_lane : view_pix.note_lane),
        .note_y(view_pix.in_settings ? 11'(PREVIEW_Y) : view_pix.note_y),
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

    wire text_on = de && ((|key_on) || jp_on || jg_on || jm_on);

    logic [11:0] text_rgb;
    always_comb begin
        text_rgb = 12'hFFF;
        if      (|key_on) text_rgb = 12'hAAA;
        else if (jp_on)   text_rgb = 12'hFE4;
        else if (jg_on)   text_rgb = 12'h6F8;
        else if (jm_on)   text_rgb = 12'hF55;
    end

    // ---------- Mixing: text > note (blended) > playfield ----------
    wire [11:0] pf_rgb   = {pf_r, pf_g, pf_b};
    wire [11:0] game_rgb = blend12(note_rgb, pf_rgb, int'(note_alpha));
    wire        menu_vis = de && view_pix.in_settings && menu_panel;
    wire [11:0] out_rgb  = menu_vis ? (menu_on ? menu_rgb : 12'h000)
                         : text_on  ? text_rgb : game_rgb;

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
