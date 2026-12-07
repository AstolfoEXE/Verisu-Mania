// Stand-alone audio test for the Nexys A7 (not part of the game).
//   BTND (held): 440 Hz test tone, to check the audio jack
//   BTNC:        play LEN_BYTES samples from the QSPI flash at AUDIO_BASE
//   BTNU:        stop
// Samples are raw unsigned 8-bit mono at 16 kHz (see the steps in the repo notes):
//   ffmpeg -i song.mp3 -t 30 -ac 1 -ar 16000 -f u8 song.raw
// LED[0] playing, LED[1] tone, LED[2] flash selected, LED[15:8] current sample.
module audio_test_top #(
    parameter logic [23:0] AUDIO_BASE = 24'h400000,   // 4 MiB, past the bitstream
    parameter int          LEN_BYTES  = 480000        // 30 s at 16 kHz
) (
    input  logic        CLK100MHZ,
    input  logic        BTNC, BTNU, BTND,
    output logic [15:0] LED,
    output logic        AUD_PWM,
    output logic        AUD_SD,
    output logic        QSPI_CSN,
    inout  wire  [3:0]  QSPI_DQ
);
    logic [3:0] por = 4'hF;
    always_ff @(posedge CLK100MHZ) por <= {por[2:0], 1'b0};
    wire rst = por[3];

    // 16 kHz sample tick
    logic [12:0] div  = 13'd0;
    logic        tick = 1'b0;
    always_ff @(posedge CLK100MHZ) begin
        tick <= 1'b0;
        if (div == 13'd6249) begin
            div  <= 13'd0;
            tick <= 1'b1;
        end else begin
            div <= div + 13'd1;
        end
    end

    logic bc, bu;
    button_conditioner b_c (.clk(CLK100MHZ), .rst(rst), .btn(BTNC), .pulse(bc));
    button_conditioner b_u (.clk(CLK100MHZ), .rst(rst), .btn(BTNU), .pulse(bu));

    // Flash reader
    logic [7:0] fdata;
    logic       fbusy, fopen, mosi;
    logic       start_p = 1'b0, stop_p = 1'b0;
    logic       playing = 1'b0;
    logic [18:0] n      = 19'd0;

    wire next_p = tick && playing && fopen && !fbusy;
    wire miso   = QSPI_DQ[1];

    assign QSPI_DQ[0]   = mosi;
    assign QSPI_DQ[1]   = 1'bz;
    assign QSPI_DQ[3:2] = 2'b11;       // WP# and HOLD# must stay high in single-bit mode

    flash_audio_reader #(.DIV(2), .SIM(1'b0)) reader (
        .clk(CLK100MHZ), .rst(rst),
        .start(start_p), .addr(AUDIO_BASE), .stop(stop_p), .next(next_p),
        .data(fdata), .busy(fbusy), .open_o(fopen),
        .qspi_csn(QSPI_CSN), .qspi_mosi(mosi), .qspi_miso(miso),
        .sck_sim()
    );

    always_ff @(posedge CLK100MHZ) begin
        start_p <= 1'b0;
        stop_p  <= 1'b0;
        if (rst) begin
            playing <= 1'b0;
            n       <= 19'd0;
        end else if (!playing) begin
            if (bc) begin
                playing <= 1'b1;
                start_p <= 1'b1;
                n       <= 19'd0;
            end
        end else begin
            if (next_p) n <= n + 19'd1;
            if (bu || n == 19'(LEN_BYTES)) begin
                playing <= 1'b0;
                stop_p  <= 1'b1;
            end
        end
    end

    // 440 Hz square tone: phase advances 440/16000 of a turn per sample
    logic [15:0] ph = 16'd0;
    always_ff @(posedge CLK100MHZ) if (tick) ph <= ph + 16'd1802;
    wire [7:0] tone = ph[15] ? 8'd192 : 8'd64;

    wire [7:0] sample = BTND ? tone : (playing ? fdata : 8'd128);

    pwm_audio pwm (.clk(CLK100MHZ), .sample(sample), .aud_pwm(AUD_PWM), .aud_sd(AUD_SD));

    assign LED[0]    = playing;
    assign LED[1]    = BTND;
    assign LED[2]    = fopen;
    assign LED[7:3]  = 5'd0;
    assign LED[15:8] = sample;
endmodule
