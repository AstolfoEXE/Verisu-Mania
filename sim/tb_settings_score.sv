`timescale 1ns / 1ps
// Phase 3 scoring and phase 5 settings together: a Perfect is scored, opening
// the settings screen stops the song, closing it leaves the run stopped, and
// Enter starts a clean run afterwards.
module tb_settings_score;
    logic clk = 0;
    logic ps2_clk = 1, ps2_data = 1;
    logic btnc = 0, btnd = 0, btnu = 0;

    logic [3:0] VGA_R, VGA_G, VGA_B;
    logic VGA_HS, VGA_VS;
    logic [15:0] LED;

    int errors = 0;

    pulse4_top #(
        .PREROLL_MS(0),
        .TEST_NOTE_TIME(60),
        .SONG_END_MS(400)
    ) dut (
        .CLK100MHZ(clk),
        .PS2_CLK(ps2_clk), .PS2_DATA(ps2_data),
        .BTNC(btnc), .BTNU(btnu), .BTND(btnd), .BTNL(1'b0), .BTNR(1'b0),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .LED(LED)
    );

    always #5 clk = ~clk;

    localparam int CLK_HALF = 20_000;

    task automatic ps2_byte(input logic [7:0] b);
        logic [10:0] frame;
        logic        parity;
        parity = ~(^b);
        frame  = {1'b1, parity, b, 1'b0};

        for (int i = 0; i < 11; i++) begin
            ps2_data = frame[i];
            #(CLK_HALF);
            ps2_clk = 1'b0;
            #(CLK_HALF);
            ps2_clk = 1'b1;
        end
        #(CLK_HALF*4);
    endtask

    task automatic tap(input logic [7:0] code);
        ps2_byte(code);
        ps2_byte(8'hF0);
        ps2_byte(code);
    endtask

    // Hold past the 10 ms debounce, then stay low long enough that the next
    // press is seen as a new one (the conditioner needs 10 ms of release).
    task automatic press_btnc();
        btnc = 1'b1;
        #12_000_000;
        btnc = 1'b0;
        #12_000_000;
    endtask

    task automatic press_up();
        btnu = 1'b1;
        #12_000_000;
        btnu = 1'b0;
        #12_000_000;
    endtask

    initial begin
        #200_000;

        tap(8'h5A);                       // Enter: start
        if (dut.playing !== 1'b1) begin
            errors++;
            $display("FAIL: song did not start");
        end

        while (dut.song_time < 32'sd58) @(posedge clk);
        tap(8'h23);                       // D on the note

        repeat (100) @(posedge clk);
        if (dut.score !== 24'd300 || dut.cnt_p !== 14'd1) begin
            errors++;
            $display("FAIL: score %0d, Perfects %0d", dut.score, dut.cnt_p);
        end

        press_btnc();                     // open settings mid-run
        repeat (50) @(posedge clk);
        if (dut.in_settings !== 1'b1) begin
            errors++;
            $display("FAIL: settings did not open");
        end
        if (dut.playing !== 1'b0) begin
            errors++;
            $display("FAIL: song kept playing in settings");
        end

        // Presses must not score while the settings screen is open
        tap(8'h23);
        repeat (100) @(posedge clk);
        if (dut.score !== 24'd300) begin
            errors++;
            $display("FAIL: press scored in settings (score %0d)", dut.score);
        end

        // Up from the first row wraps to BACK; Center there closes the screen.
        press_up();
        repeat (50) @(posedge clk);
        if (dut.menu_row !== 3'd6) begin
            errors++;
            $display("FAIL: menu row %0d, expected 6 (BACK)", dut.menu_row);
        end
        press_btnc();
        repeat (50) @(posedge clk);

        if (dut.in_settings !== 1'b0) begin
            errors++;
            $display("FAIL: settings did not close on BACK");
        end
        if (dut.playing !== 1'b0) begin
            errors++;
            $display("FAIL: song restarted by itself after settings");
        end
        if (dut.results_active !== 1'b0) begin
            errors++;
            $display("FAIL: results screen appeared after leaving settings");
        end
        if (dut.score !== 24'd300 || dut.cnt_p !== 14'd1) begin
            errors++;
            $display("FAIL: score lost across settings (score %0d P %0d)",
                     dut.score, dut.cnt_p);
        end

        tap(8'h5A);                       // Enter: fresh run
        repeat (200) @(posedge clk);
        if (dut.score !== 24'd0 || dut.cnt_p !== 14'd0 || dut.results_active !== 1'b0) begin
            errors++;
            $display("FAIL: restart left score %0d P %0d res %0b",
                     dut.score, dut.cnt_p, dut.results_active);
        end

        if (errors == 0) $display("PASS: settings + score");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end

    initial begin
        #800_000_000;
        $display("FAIL: watchdog (t=%0t in_settings=%0b playing=%0b)", $time,
                 dut.in_settings, dut.playing);
        $finish;
    end
endmodule
