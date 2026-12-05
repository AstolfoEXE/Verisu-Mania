// While waiting, offers the next letter or digit press as the new binding for
// `lane`. Releases and extended keys are ignored. Other keys, and keys already
// used by another lane, are rejected and it keeps waiting.
module keybind_capture
    import pulse4_pkg::*;
(
    input  logic        clk,
    input  logic        rst,
    input  logic        start,
    input  logic        cancel,
    input  logic [1:0]  lane,
    input  logic        ev_valid,
    input  logic [7:0]  ev_code,
    input  logic        ev_ext,
    input  logic        ev_break,
    input  logic [31:0] keybinds,
    output logic        waiting,
    output logic        rejected,
    output logic        bind_we
);
    wire make = ev_valid && !ev_ext && !ev_break;

    logic duplicate;
    always_comb begin
        duplicate = 1'b0;
        for (int i = 0; i < 4; i++)
            if (i != int'(lane) && keybinds[8*i +: 8] == ev_code) duplicate = 1'b1;
    end

    wire usable = (key_char(ev_code) != 8'h00) && !duplicate;
    assign bind_we = waiting && !cancel && make && usable;

    always_ff @(posedge clk) begin
        if (rst || cancel) begin
            waiting  <= 1'b0;
            rejected <= 1'b0;
        end else if (start) begin
            waiting  <= 1'b1;
            rejected <= 1'b0;
        end else if (waiting && make) begin
            waiting  <= !usable;
            rejected <= !usable;
        end
    end
endmodule
