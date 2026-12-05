module key_tracker (
    input  logic       clk,
    input  logic       rst,
    input  logic       ev_valid,
    input  logic [7:0] ev_code,
    input  logic       ev_ext,
    input  logic       ev_break,
    input  logic [31:0] keybinds,    // [7:0] lane 1 ... [31:24] lane 4

    output logic [3:0] lane_down,
    output logic [3:0] lane_press,   // one-clock pulse on up -> down
    output logic       enter_down,
    output logic       enter_press
);
    logic [3:0] lane_hit;
    logic       enter_hit;

    always_comb begin
        lane_hit  = 4'b0000;
        enter_hit = 1'b0;
        if (ev_valid && !ev_ext) begin
            for (int i = 0; i < 4; i++)
                lane_hit[i] = (ev_code == keybinds[8*i +: 8]);
            enter_hit = (ev_code == 8'h5A);          // Enter (not keypad Enter)
        end
    end

    logic [31:0] binds_q;

    always_ff @(posedge clk) begin
        binds_q     <= keybinds;
        lane_press  <= 4'b0000;
        enter_press <= 1'b0;
        if (rst) begin
            lane_down  <= 4'b0000;
            enter_down <= 1'b0;
        end else begin
            for (int i = 0; i < 4; i++) begin
                if (lane_hit[i]) begin
                    if (!ev_break) begin
                        if (!lane_down[i]) lane_press[i] <= 1'b1;
                        lane_down[i] <= 1'b1;
                    end else begin
                        lane_down[i] <= 1'b0;
                    end
                end
            end
            // a rebound lane must not stay stuck "held"
            for (int i = 0; i < 4; i++)
                if (keybinds[8*i +: 8] != binds_q[8*i +: 8]) lane_down[i] <= 1'b0;
            if (enter_hit) begin
                if (!ev_break) begin
                    if (!enter_down) enter_press <= 1'b1;
                    enter_down <= 1'b1;
                end else begin
                    enter_down <= 1'b0;
                end
            end
        end
    end
endmodule