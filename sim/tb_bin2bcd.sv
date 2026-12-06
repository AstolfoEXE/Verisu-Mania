`timescale 1ns / 1ps
// Double-dabble binary to BCD conversion.
module tb_bin2bcd;
    logic [23:0]        bin;
    logic [31:0]        bcd;
    logic [15:0]        bin14;
    logic [15:0]        bcd4;
    int errors = 0;

    bin2bcd #(.BIN_W(24), .DIGITS(8)) d8 (.bin(bin), .bcd(bcd));
    bin2bcd #(.BIN_W(14), .DIGITS(4)) d4 (.bin(bin14), .bcd(bcd4));

    task automatic check8(input int v);
        bin = 24'(v);
        #1;
        // Expected packed BCD: hex digits of the decimal value.
        begin
            automatic int t = v;
            automatic logic [31:0] e = 32'd0;
            for (int k = 0; k < 8; k++) begin
                e[4*k +: 4] = 4'(t % 10);
                t = t / 10;
            end
            if (bcd !== e) begin
                errors++;
                $display("FAIL check8(%0d): got %h expected %h", v, bcd, e);
            end
        end
    endtask

    task automatic check4(input int v);
        begin
            automatic int t = v;
            automatic logic [15:0] e = 16'd0;
            bin14 = 14'(v);
            for (int k = 0; k < 4; k++) begin
                e[4*k +: 4] = 4'(t % 10);
                t = t / 10;
            end
            #1;
            if (bcd4 !== e) begin
                errors++;
                $display("FAIL check4(%0d): got %0h expected %0h", v, bcd4, e);
            end
        end
    endtask

    initial begin
        check8(0);
        check8(1);
        check8(9);
        check8(10);
        check8(99);
        check8(100);
        check8(300);
        check8(1000);
        check8(12345);
        check8(999999);
        check8(16777215);

        check4(0);
        check4(7);
        check4(10);
        check4(99);
        check4(1234);
        check4(9999);

        if (errors == 0) $display("PASS: bin2bcd");
        else             $display("FAILED: %0d error(s)", errors);
        $finish;
    end
endmodule
