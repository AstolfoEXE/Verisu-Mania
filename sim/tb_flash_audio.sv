`timescale 1ns / 1ps

// Simple behavioral model of the flash: READ (0x03), 24-bit address, then bytes
// stream out, MSB first, changing on the falling edge of SCK.
// The byte stored at address A is A[7:0] ^ A[15:8] ^ 8'hA5.
module flash_model (
    input  logic csn,
    input  logic sck,
    input  logic mosi,
    output logic miso
);
    function automatic logic [7:0] byte_at(input logic [23:0] a);
        return a[7:0] ^ a[15:8] ^ 8'hA5;
    endfunction

    int          cnt = 0;
    int          sessions = 0;        // number of times the chip was selected
    logic [31:0] sh  = 32'd0;
    logic [23:0] addr = 24'd0;
    logic [7:0]  ob  = 8'd0;
    int          bitidx = 7;
    logic        bad_cmd = 1'b0;

    initial miso = 1'b0;

    always @(negedge csn) begin
        cnt = 0;
        sh  = 32'd0;
        sessions++;
    end

    always @(posedge csn) miso = 1'bz;

    always @(posedge sck) begin
        if (!csn) begin
            cnt++;
            if (cnt <= 32) begin
                sh = {sh[30:0], mosi};
                if (cnt == 32) begin
                    addr    = sh[23:0];
                    if (sh[31:24] != 8'h03) bad_cmd = 1'b1;
                    ob      = byte_at(addr);
                    bitidx  = 7;
                end
            end else begin
                bitidx--;
                if (bitidx < 0) begin
                    addr++;
                    ob     = byte_at(addr);
                    bitidx = 7;
                end
            end
        end
    end

    always @(negedge sck) begin
        if (!csn && cnt >= 32) miso = ob[bitidx];
    end
endmodule


module tb_flash_audio;
    logic clk = 0, rst = 1, start = 0, stop = 0, next = 0;
    logic [23:0] addr = 24'h400000;

    logic [7:0] data;
    logic       busy, open_o, csn, mosi, miso, sck;

    int errors = 0;
    int warm_edges = 0;

    flash_audio_reader #(.DIV(2), .SETTLE_CLKS(100), .SIM(1'b1)) dut (
        .clk(clk), .rst(rst),
        .start(start), .addr(addr), .stop(stop), .next(next),
        .data(data), .busy(busy), .open_o(open_o),
        .qspi_csn(csn), .qspi_mosi(mosi), .qspi_miso(miso), .sck_sim(sck)
    );

    flash_model flash (.csn(csn), .sck(sck), .mosi(mosi), .miso(miso));

    // Clock pulses sent while the chip is deselected (the startup dummy clocks)
    always @(posedge sck) if (csn === 1'b1) warm_edges++;

    logic pwm, sd;
    pwm_audio u_pwm (.clk(clk), .sample(8'd64), .aud_pwm(pwm), .aud_sd(sd));

    always #5 clk = ~clk;

    function automatic logic [7:0] expect_at(input logic [23:0] a);
        return a[7:0] ^ a[15:8] ^ 8'hA5;
    endfunction

    task automatic open_at(input logic [23:0] a);
        addr = a;
        @(posedge clk); #1 start = 1'b1;
        @(posedge clk); #1 start = 1'b0;
        repeat (3) @(posedge clk);
        while (busy) @(posedge clk);
        #1;
    endtask

    task automatic read_byte(output logic [7:0] b);
        @(posedge clk); #1 next = 1'b1;
        @(posedge clk); #1 next = 1'b0;
        repeat (3) @(posedge clk);
        while (busy) @(posedge clk);
        #1;
        b = data;
    endtask

    task automatic check(input bit cond, input string msg);
        if (!cond) begin
            errors++;
            $display("FAIL: %s", msg);
        end
    endtask

    logic [7:0] b;
    int high;

    initial begin
        repeat (5) @(posedge clk); #1;
        rst = 1'b0;

        // dummy clocks, settle wait and the throwaway read must finish by themselves
        while (busy !== 1'b0) @(posedge clk);
        #1;
        check(csn === 1'b1, "chip not selected after the startup sequence");
        check(warm_edges == 8, "8 dummy clocks are sent after reset");
        check(flash.sessions == 1, "exactly one throwaway read at startup");
        check(flash.addr === 24'h000001 || flash.addr === 24'h000000,
              "throwaway read was at address 0");

        // A start before the throwaway read is finished must not be needed:
        // read 100 bytes starting at 0x400000
        open_at(24'h400000);
        check(csn === 1'b0 && open_o === 1'b1, "chip selected after start");
        check(flash.bad_cmd === 1'b0, "every command byte is 0x03");
        check(flash.addr === 24'h400000, "flash saw the right address");
        check(flash.sessions == 2, "second session is the real read");

        for (int i = 0; i < 100; i++) begin
            read_byte(b);
            if (b !== expect_at(24'h400000 + i)) begin
                errors++;
                $display("FAIL: byte %0d got %02h expected %02h", i, b, expect_at(24'h400000 + i));
            end
        end

        // Release and open again somewhere else
        @(posedge clk); #1 stop = 1'b1;
        @(posedge clk); #1 stop = 1'b0;
        repeat (4) @(posedge clk);
        check(csn === 1'b1 && open_o === 1'b0, "chip released after stop");

        open_at(24'h400123);
        for (int i = 0; i < 4; i++) begin
            read_byte(b);
            if (b !== expect_at(24'h400123 + i)) begin
                errors++;
                $display("FAIL: second read byte %0d got %02h expected %02h", i, b, expect_at(24'h400123 + i));
            end
        end

        // PWM duty: sample 64 of 256 must be high (floating) 64 clocks per period
        repeat (512) @(posedge clk);
        high = 0;
        repeat (256) begin
            @(posedge clk); #1;
            if (pwm === 1'bz) high++;
        end
        check(high == 64, "PWM duty for sample 64 is 64 of 256 clocks");
        check(sd === 1'b1, "amplifier enable is high");

        if (errors == 0) $display("PASS: flash_audio");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end

    initial begin
        #100_000_000;
        $display("FAIL: watchdog timeout");
        $finish;
    end
endmodule
