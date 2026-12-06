// Binary to packed BCD, one 4-bit digit per place, least significant in [3:0].
// Classic double-dabble ("shift and add 3"), fully combinational.
// Intended for the pixel clock domain (25 MHz) where the long carry chain is
// comfortable; it is used only for numbers on the results and HUD layers.
module bin2bcd #(
    parameter int BIN_W  = 24,
    parameter int DIGITS = 8
) (
    input  logic [BIN_W-1:0]     bin,
    output logic [4*DIGITS-1:0]  bcd
);
    always_comb begin : dabble
        logic [BIN_W-1:0]    b;
        logic [4*DIGITS-1:0] d;

        b = bin;
        d = '0;

        for (int i = BIN_W - 1; i >= 0; i--) begin
            // Add 3 to any digit that is 5 or more, then shift left by one.
            for (int j = 0; j < DIGITS; j++) begin
                if (d[4*j +: 4] >= 4'd5) d[4*j +: 4] = d[4*j +: 4] + 4'd3;
            end
            d = {d[4*DIGITS-2:0], b[i]};
        end

        bcd = d;
    end
endmodule
