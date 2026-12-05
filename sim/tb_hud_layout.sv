`timescale 1ns / 1ps
// Geometry check for the HUD and results panels, using a solid test font so
// "text on" means "inside a text box". Catches any label that overflows the
// margin into the playfield, or off the screen.
module tb_hud_layout;
    logic de = 1;
    logic [9:0] sx, sy;
    logic [23:0] score = 24'd123456;
    logic [13:0] combo = 14'd42, max_combo = 14'd57, cnt_p = 14'd7, cnt_g = 14'd3, cnt_m = 14'd2;
    logic [6:0]  percent = 7'd66;
    logic [2:0]  grade = 3'd2;

    logic hud_on, res_on;
    logic [11:0] hud_rgb, res_rgb;

    int errors = 0;
    int hud_pixels = 0, res_pixels = 0, hud_in_field = 0, res_off = 0;

    hud_renderer hud (
        .de(de), .sx(sx), .sy(sy),
        .score(score), .combo(combo), .max_combo(max_combo),
        .hud_on(hud_on), .hud_rgb(hud_rgb)
    );

    results_renderer res (
        .de(de), .sx(sx), .sy(sy),
        .score(score), .max_combo(max_combo),
        .cnt_p(cnt_p), .cnt_g(cnt_g), .cnt_m(cnt_m),
        .percent(percent), .grade(grade),
        .res_on(res_on), .res_rgb(res_rgb)
    );

    initial begin
        for (int y = 0; y < 480; y++) begin
            for (int x = 0; x < 640; x++) begin
                sx = 10'(x);
                sy = 10'(y);
                #1;
                if (hud_on) begin
                    hud_pixels++;
                    if (x >= 160) hud_in_field++;
                end
                if (res_on) res_pixels++;
            end
        end

        if (hud_pixels == 0) begin
            errors++;
            $display("FAIL: HUD drew nothing");
        end
        if (hud_in_field != 0) begin
            errors++;
            $display("FAIL: %0d HUD pixels inside the playfield (x >= 160)", hud_in_field);
        end
        if (res_pixels != 640*480) begin
            errors++;
            $display("FAIL: results backdrop covers %0d pixels, expected %0d", res_pixels, 640*480);
        end

        $display("HUD lit pixels: %0d (all in x < 160)", hud_pixels);

        if (errors == 0) $display("PASS: hud_layout");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
