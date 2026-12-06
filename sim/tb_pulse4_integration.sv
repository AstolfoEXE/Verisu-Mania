`timescale 1ns / 1ps
// End-to-end check of the phase 3 path through the real top level:
//   PS/2 keypresses -> key_tracker -> lane_judge -> score_combo -> divider -> results
//
// Short timings keep the run fast: no preroll, the note lands at 500 ms and the
// song ends at 120 ms. One Perfect hit should give score 300, combo 1 and
// accuracy 100%, grade S.
module tb_pulse4_integration;
    logic clk = 0;
    logic ps2_clk = 1, ps2_data = 1;

    logic [3:0] VGA_R, VGA_G, VGA_B;
    logic VGA_HS, VGA_VS;
    logic [15:0] LED;

    int errors = 0;

    pulse4_top #(
        .PREROLL_MS(0),
        .TEST_NOTE_TIME(60),
        .SONG_END_MS(120)
    ) dut (
        .CLK100MHZ(clk),
        .PS2_CLK(ps2_clk), .PS2_DATA(ps2_data),
        .BTNC(1'b0), .BTNU(1'b0), .BTND(1'b0), .BTNL(1'b0), .BTNR(1'b0),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .LED(LED)
    );

    always #5 clk = ~clk;   // 100 MHz

    localparam int CLK_HALF = 20_000;   // 20 us half period -> ~40 us per bit

    // Send one PS/2 byte: start, 8 data bits LSB first, odd parity, stop.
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

    task automatic press_d();
        ps2_byte(8'h23);
        ps2_byte(8'hF0);
        ps2_byte(8'h23);
    endtask

    // Enter: make code then break code, so a later press is not a typematic repeat.
    task automatic press_enter();
        ps2_byte(8'h5A);
        ps2_byte(8'hF0);
        ps2_byte(8'h5A);
    endtask

    initial begin
        // Boot: hold reset (internal power-on reset) and let the keyboard settle.
        #200_000;

        // Enter starts the song.
        press_enter();

        if (dut.playing !== 1'b1) begin
            errors++;
            $display("FAIL: playing did not assert after Enter (playing=%0b)", dut.playing);
        end

        // Wait until the note is on the hit line, then press D.
        while (dut.song_time < 32'sd58) @(posedge clk);
        press_d();

        // Let the judgment and counters settle.
        repeat (100) @(posedge clk);

        if (dut.cnt_p !== 14'd1) begin
            errors++;
            $display("FAIL: expected 1 Perfect, counts P/G/M = %0d/%0d/%0d",
                     dut.cnt_p, dut.cnt_g, dut.cnt_m);
        end
        if (dut.score !== 24'd300) begin
            errors++;
            $display("FAIL: score %0d, expected 300", dut.score);
        end
        if (dut.max_combo !== 14'd1) begin
            errors++;
            $display("FAIL: max combo %0d, expected 1", dut.max_combo);
        end

        // Walk away: the song ends at 1000 ms and the results screen appears.
        while (dut.results_active !== 1'b1) @(posedge clk);
        repeat (200) @(posedge clk);

        if (dut.percent !== 7'd100) begin
            errors++;
            $display("FAIL: accuracy %0d%%, expected 100%%", dut.percent);
        end
        if (dut.grade !== 3'd4) begin
            errors++;
            $display("FAIL: grade %0d, expected 4 (S)", dut.grade);
        end

        // A second Enter must clear everything and restart.
        press_enter();
        repeat (200) @(posedge clk);

        if (dut.score !== 24'd0 || dut.cnt_p !== 14'd0 || dut.results_active !== 1'b0) begin
            errors++;
            $display("FAIL: restart did not clear state (score=%0d P=%0d res=%0b)",
                     dut.score, dut.cnt_p, dut.results_active);
        end

        if (errors == 0) $display("PASS: pulse4 integration");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end

    // Watchdog
    initial begin
        #500_000_000;
        $display("FAIL: watchdog timeout (song_time=%0d results=%0b)",
                 dut.song_time, dut.results_active);
        $finish;
    end
endmodule
