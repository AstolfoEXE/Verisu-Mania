module pulse4_top
    import pulse4_pkg::*;
    import shape_pkg::*;
(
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

    // Note skin: SKIN_BAR or SKIN_CIRCLE (menu setting comes later)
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

    // ---------- Song timeline and test note (100 MHz domain) ----------
    localparam int TEST_NOTE_TIME = 3000;

    logic playing = 1'b0;
    always_ff @(posedge CLK100MHZ) if (enter_press) playing <= 1'b1;

    logic signed [31:0] song_time;
    logic               song_zero;

    song_timer timer (
        .clk(CLK100MHZ), .reset(rst_game),
        .start(enter_press), .running(playing),
        .tick_ms(), .song_zero(song_zero), .song_time_ms(song_time)
    );

    logic               nv;
    logic [1:0]         nl;
    logic signed [10:0] ny;

    single_note_scheduler #(.NOTE_TIME_MS(TEST_NOTE_TIME)) note_sched (
        .clk(CLK100MHZ), .song_time_ms(song_time),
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
        if (enter_press) begin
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
        if (enter_press) last_judge <= 2'd0;
        else if (judge_valid) begin
            last_judge <= judge;
            last_err   <= error_ms;
        end
    end

    // ---------- Snapshot into the pixel domain ----------
    // {last_judge[1:0], note_visible, note_lane[1:0], note_y[10:0]}
    logic [15:0] view_pix;
    snapshot_cdc #(.W(16)) view_cdc (
        .clk_src(CLK100MHZ), .src_data({last_judge, nv && !hit_done, nl, ny}),
        .clk_dst(clk_pix),   .dst_data(view_pix)
    );

    wire [1:0] judge_pix = view_pix[15:14];

    // ---------- Note drawing ----------
    logic        note_on;
    logic [2:0]  note_alpha;
    logic [11:0] note_rgb;

    note_renderer note_r (
        .de(de), .sx(sx), .sy(sy),
        .note_visible(view_pix[13]), .note_lane(view_pix[12:11]),
        .note_y(view_pix[10:0]),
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
    wire [11:0] out_rgb  = text_on ? text_rgb : game_rgb;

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
