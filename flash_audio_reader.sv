// Reads bytes one at a time from the Nexys A7 QSPI flash (S25FL128S) using the
// plain single-bit READ command (0x03). The chip select and data pins are
// ordinary user pins after configuration; the clock goes out through the
// STARTUPE2 primitive.
//
// STARTUPE2 swallows the first three clock cycles after configuration (they
// switch the clock source), so after reset this module sends 8 dummy clocks
// with the chip deselected before it accepts a start.
//
// Use: pulse start with the 24-bit byte address. When busy falls, pulse next
// to read the following byte; when busy falls again, data holds that byte.
// The chip stays selected between bytes (the clock idles low), so the address
// advances by itself. Pulse stop to release it.
//
// Each SCK half period is DIV clocks, so SCK = clk / (2*DIV).
// DIV = 2 gives 25 MHz at 100 MHz, below the 50 MHz limit of the 0x03 read.
// SIM = 1 puts SCK on sck_sim instead of STARTUPE2 (for the testbench).
module flash_audio_reader #(
    parameter int DIV = 2,
    parameter bit SIM = 1'b0
) (
    input  logic        clk,
    input  logic        rst,
    input  logic        start,
    input  logic [23:0] addr,
    input  logic        stop,
    input  logic        next,
    output logic [7:0]  data,
    output logic        busy,
    output logic        open_o,       // chip is selected

    output logic        qspi_csn,
    output logic        qspi_mosi,
    input  logic        qspi_miso,
    output logic        sck_sim
);
    typedef enum logic [1:0] {S_WARM, S_IDLE, S_XFER, S_HOLD} st_t;

    st_t         st      = S_WARM;
    logic        sck     = 1'b0;
    logic        phase   = 1'b0;      // 0 = clock low half, 1 = clock high half
    logic        is_cmd  = 1'b0;
    logic        stop_q  = 1'b0;
    logic [31:0] tx      = 32'd0;
    logic [7:0]  rx      = 8'd0;
    logic [5:0]  bits    = 6'd0;
    logic [3:0]  cnt     = 4'd0;

    assign busy   = (st == S_XFER) || (st == S_WARM);
    assign open_o = (st == S_XFER) || (st == S_HOLD);

    always_ff @(posedge clk) begin
        if (rst) begin
            st        <= S_WARM;
            sck       <= 1'b0;
            phase     <= 1'b0;
            qspi_csn  <= 1'b1;
            qspi_mosi <= 1'b0;
            cnt       <= 4'd0;
            bits      <= 6'd8;        // dummy clock pulses
            stop_q    <= 1'b0;
            data      <= 8'd128;
        end else begin
            if (stop && (st == S_XFER || st == S_HOLD)) stop_q <= 1'b1;

            case (st)
                S_WARM: begin
                    qspi_csn <= 1'b1;       // chip deselected: it ignores these clocks
                    if (!phase) begin
                        if (cnt == 4'(DIV-1)) begin
                            cnt   <= 4'd0;
                            phase <= 1'b1;
                            sck   <= 1'b1;
                        end else begin
                            cnt <= cnt + 4'd1;
                        end
                    end else begin
                        if (cnt == 4'(DIV-1)) begin
                            cnt   <= 4'd0;
                            phase <= 1'b0;
                            sck   <= 1'b0;
                            bits  <= bits - 6'd1;
                            if (bits == 6'd1) st <= S_IDLE;
                        end else begin
                            cnt <= cnt + 4'd1;
                        end
                    end
                end

                S_IDLE: begin
                    qspi_csn <= 1'b1;
                    sck      <= 1'b0;
                    phase    <= 1'b0;
                    cnt      <= 4'd0;
                    stop_q   <= 1'b0;
                    if (start) begin
                        qspi_csn <= 1'b0;
                        tx       <= {8'h03, addr};
                        bits     <= 6'd32;
                        is_cmd   <= 1'b1;
                        data     <= 8'd128;
                        st       <= S_XFER;
                    end
                end

                S_XFER: begin
                    if (!phase) begin
                        qspi_mosi <= tx[31];
                        if (cnt == 4'(DIV-1)) begin
                            cnt   <= 4'd0;
                            phase <= 1'b1;
                            sck   <= 1'b1;
                            rx    <= {rx[6:0], qspi_miso};   // sampled at the rising edge
                        end else begin
                            cnt <= cnt + 4'd1;
                        end
                    end else begin
                        if (cnt == 4'(DIV-1)) begin
                            cnt   <= 4'd0;
                            phase <= 1'b0;
                            sck   <= 1'b0;
                            tx    <= {tx[30:0], 1'b0};
                            bits  <= bits - 6'd1;
                            if (bits == 6'd1) begin
                                if (!is_cmd) data <= rx;
                                is_cmd <= 1'b0;
                                st     <= S_HOLD;
                            end
                        end else begin
                            cnt <= cnt + 4'd1;
                        end
                    end
                end

                S_HOLD: begin
                    if (stop || stop_q) begin
                        qspi_csn <= 1'b1;
                        stop_q   <= 1'b0;
                        st       <= S_IDLE;
                    end else if (next) begin
                        tx   <= 32'd0;
                        bits <= 6'd8;
                        st   <= S_XFER;
                    end
                end

                default: st <= S_IDLE;
            endcase
        end
    end

    // The flash clock pin is only reachable through STARTUPE2 after configuration
    if (SIM) begin : g_sim
        assign sck_sim = sck;
    end else begin : g_cclk
        assign sck_sim = 1'b0;

        STARTUPE2 #(
            .PROG_USR("FALSE"),
            .SIM_CCLK_FREQ(0.0)
        ) u_startup (
            .CFGCLK(), .CFGMCLK(), .EOS(), .PREQ(),
            .CLK(1'b0), .GSR(1'b0), .GTS(1'b0),
            .KEYCLEARB(1'b1), .PACK(1'b0),
            .USRCCLKO(sck), .USRCCLKTS(1'b0),
            .USRDONEO(1'b1), .USRDONETS(1'b1)
        );
    end
endmodule
