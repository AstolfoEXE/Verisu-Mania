// PWM driver for the Nexys A7 mono audio jack.
// AUD_PWM is open-drain: driven low for a 0 and left floating (pulled up on
// the board) for a 1. The carrier is clk / 256 (about 390 kHz at 100 MHz); the
// on-board low-pass filter turns the duty cycle back into a voltage.
// sample is unsigned: 0 = lowest, 128 = silence, 255 = highest.
module pwm_audio (
    input  logic       clk,
    input  logic [7:0] sample,
    output logic       aud_pwm,
    output logic       aud_sd      // amplifier enable, must be high
);
    logic [7:0] cnt  = 8'd0;
    logic [7:0] s_q  = 8'd128;

    always_ff @(posedge clk) begin
        cnt <= cnt + 8'd1;
        if (cnt == 8'hFF) s_q <= sample;     // change duty only at a period boundary
    end

    assign aud_pwm = (cnt < s_q) ? 1'bz : 1'b0;
    assign aud_sd  = 1'b1;
endmodule
