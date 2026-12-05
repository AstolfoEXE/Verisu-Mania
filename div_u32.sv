// Sequential unsigned divider, 32 iterations, one bit per clock.
// Used once per song to turn the accuracy fraction into a percentage, so a
// slow divider costs nothing. quot is valid in the cycle done pulses.
module div_u32 (
    input  logic        clk,
    input  logic        rst,
    input  logic        start,     // one-clock pulse
    input  logic [31:0] numer,
    input  logic [31:0] denom,

    output logic [31:0] quot,
    output logic [31:0] rem,
    output logic        busy,
    output logic        done       // one-clock pulse
);
    logic [31:0] q, r, n, d;
    logic [32:0] trial;
    logic [5:0]  i;
    logic        running;

    always_ff @(posedge clk) begin
        done <= 1'b0;

        if (rst) begin
            running <= 1'b0;
            busy    <= 1'b0;
            q       <= 32'd0;
            r       <= 32'd0;
            quot    <= 32'd0;
            rem     <= 32'd0;
        end else if (start) begin
            n <= numer;
            d <= denom;
            q <= 32'd0;
            r <= 32'd0;

            if (denom == 32'd0) begin
                quot    <= 32'd0;
                rem     <= 32'd0;
                done    <= 1'b1;
                busy    <= 1'b0;
                running <= 1'b0;
            end else begin
                i       <= 6'd32;
                busy    <= 1'b1;
                running <= 1'b1;
            end
        end else if (running) begin
            if (i == 6'd0) begin
                quot    <= q;
                rem     <= r;
                done    <= 1'b1;
                busy    <= 1'b0;
                running <= 1'b0;
            end else begin
                trial = {r[30:0], n[31]};
                n     <= {n[30:0], 1'b0};
                i     <= i - 6'd1;

                if (trial >= {1'b0, d}) begin
                    r <= trial[31:0] - d;
                    q <= {q[30:0], 1'b1};
                end else begin
                    r <= trial[31:0];
                    q <= {q[30:0], 1'b0};
                end
            end
        end
    end
endmodule
