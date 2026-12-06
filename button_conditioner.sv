// Synchronizes and debounces a push button; one pulse per press.
module button_conditioner #(
    parameter int STABLE_CLKS = 1_000_000        // 10 ms at 100 MHz
) (
    input  logic clk,
    input  logic rst,
    input  logic btn,
    output logic pulse
);
    (* ASYNC_REG = "TRUE" *) logic [1:0] sync = 2'b00;
    logic                           state;
    logic [$clog2(STABLE_CLKS)-1:0] count;

    always_ff @(posedge clk) begin
        sync  <= {sync[0], btn};
        pulse <= 1'b0;
        if (rst) begin
            state <= 1'b0;
            count <= '0;
        end else if (sync[1] == state) begin
            count <= '0;
        end else if (count == STABLE_CLKS - 1) begin
            state <= sync[1];
            pulse <= sync[1];
            count <= '0;
        end else begin
            count <= count + 1'b1;
        end
    end
endmodule
