`timescale 1ns / 1ps

// Screen flow through the real top level (game mode):
//   title -> select -> settings and back -> choose song/difficulty ->
//   countdown -> playing -> results -> select (selection kept)
// Short timings: 20 ms countdown, 100 ms song.
module tb_menu_flow;
    logic clk = 0;
    logic ps2_clk = 1, ps2_data = 1;
    logic [4:0] btns = 5'b00000;      // {C, U, D, L, R}

    logic [3:0] VGA_R, VGA_G, VGA_B;
    logic VGA_HS, VGA_VS;
    logic [15:0] LED;

    int errors = 0;

    pulse4_top #(
        .PREROLL_MS(20),
        .SONG_LEN_OVERRIDE_MS(100)
    ) dut (
        .CLK100MHZ(clk),
        .PS2_CLK(ps2_clk), .PS2_DATA(ps2_data),
        .BTNC(btns[4]), .BTNU(btns[3]), .BTND(btns[2]), .BTNL(btns[1]), .BTNR(btns[0]),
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

    // Enter: make code then break code
    task automatic tap_enter();
        ps2_byte(8'h5A);
        ps2_byte(8'hF0);
        ps2_byte(8'h5A);
        repeat (50) @(posedge clk);
    endtask

    // Hold a button past the 10 ms debounce, then release long enough for the next press
    task automatic press(input int idx);
        btns[idx] = 1'b1;
        #12_000_000;
        btns[idx] = 1'b0;
        #12_000_000;
        repeat (50) @(posedge clk);
    endtask

    task automatic check(input bit cond, input string msg);
        if (!cond) begin
            errors++;
            $display("FAIL: %s", msg);
        end
    endtask

    initial begin
        #200_000;
        check(dut.flow_state === 3'd0, "boot in TITLE");

        press(4);                                   // BTNC on the title screen
        check(dut.in_settings === 1'b0 && dut.flow_state === 3'd0,
              "BTNC does nothing on TITLE");

        tap_enter();
        check(dut.flow_state === 3'd1, "Enter moves TITLE -> SELECT");

        press(4);                                   // BTNC opens settings from SELECT
        check(dut.in_settings === 1'b1, "BTNC opens settings in SELECT");

        press(3);                                   // Up from the first row wraps to BACK
        check(dut.menu_row === 3'd6, "Up in settings selects BACK");
        check(dut.sel_song === 2'd0, "Up in settings does not change the song");

        press(4);                                   // BACK closes
        check(dut.in_settings === 1'b0 && dut.flow_state === 3'd1,
              "BACK returns to SELECT");

        press(2);                                   // Down: song 1
        check(dut.sel_song === 2'd1, "Down picks song 1");
        press(0);                                   // Right: Normal -> Hard
        check(dut.sel_diff === 2'd2, "Right picks Hard");

        tap_enter();                                // start
        check(dut.flow_state === 3'd3 && dut.countdown_sec === 2'd3,
              "Enter starts the countdown at 3");

        while (dut.flow_state !== 3'd4) @(posedge clk);
        check(dut.song_time >= -32'sd3 && dut.song_time <= 32'sd3,
              "song_time is about 0 when playing starts");
        check(dut.playing === 1'b1, "playing is high in PLAYING");

        while (dut.flow_state !== 3'd5) @(posedge clk);
        repeat (50) @(posedge clk);
        check(dut.results_active === 1'b1 && dut.playing === 1'b0,
              "song end shows results");
        check(dut.song_time >= 32'sd100, "results appear at the song length");

        tap_enter();
        check(dut.flow_state === 3'd1 && dut.sel_song === 2'd1 && dut.sel_diff === 2'd2,
              "Enter on results returns to SELECT with the selection kept");

        if (errors == 0) $display("PASS: menu flow");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end

    initial begin
        #900_000_000;
        $display("FAIL: watchdog (state=%0d t=%0t)", dut.flow_state, $time);
        $finish;
    end
endmodule
