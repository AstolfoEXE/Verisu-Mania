// Turns decoded PS/2 key events into held and pressed pulses per lane.
//
// The Nexys A7 keyboard is a USB keyboard seen through a microcontroller that
// emulates PS/2, and that emulation can lose or invent key-up codes. So the
// tracker does not trust the held state blindly:
//   - a make code for a lane that still looks held counts as a new press when
//     it comes REPRESS_MIN_MS .. REPRESS_MAX_MS after the previous make code of
//     that lane (the key-up was lost). Typematic repeats come either much
//     faster (every ~30-100 ms) or only after the typematic delay, so they
//     are not counted;
//   - a make code within BOUNCE_MS after that lane's key-up is a spurious
//     repeat, it keeps the key held but is not a press;
//   - a lane held for STALE_MS without any repeat is released.
module key_tracker #(
    parameter int CLK_HZ         = 100_000_000,
    parameter int REPRESS_MIN_MS = 100,
    parameter int REPRESS_MAX_MS = 450,
    parameter int STALE_MS       = 1500,
    parameter int BOUNCE_MS      = 20
) (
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
    localparam int MS_CLKS = CLK_HZ / 1000;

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

    // 1 ms tick
    logic [16:0] ms_div  = '0;
    logic        ms_tick = 1'b0;

    always_ff @(posedge clk) begin
        ms_tick <= 1'b0;
        if (ms_div == 17'(MS_CLKS - 1)) begin
            ms_div  <= '0;
            ms_tick <= 1'b1;
        end else begin
            ms_div <= ms_div + 17'd1;
        end
    end

    logic [31:0] binds_q;
    logic [15:0] age     [4];   // ms since the last make code of the lane
    logic [15:0] brk_age [4];   // ms since the last key-up of the lane

    always_ff @(posedge clk) begin
        binds_q     <= keybinds;
        lane_press  <= 4'b0000;
        enter_press <= 1'b0;
        if (rst) begin
            lane_down  <= 4'b0000;
            enter_down <= 1'b0;
            for (int i = 0; i < 4; i++) begin
                age[i]     <= 16'hFFFF;
                brk_age[i] <= 16'hFFFF;
            end
        end else begin
            if (ms_tick) begin
                for (int i = 0; i < 4; i++) begin
                    if (age[i]     != 16'hFFFF) age[i]     <= age[i] + 16'd1;
                    if (brk_age[i] != 16'hFFFF) brk_age[i] <= brk_age[i] + 16'd1;
                end
            end

            for (int i = 0; i < 4; i++) begin
                if (lane_hit[i]) begin
                    if (!ev_break) begin
                        if (!lane_down[i]) begin
                            if (brk_age[i] >= 16'(BOUNCE_MS)) lane_press[i] <= 1'b1;
                        end else if (age[i] >= 16'(REPRESS_MIN_MS) &&
                                     age[i] <= 16'(REPRESS_MAX_MS)) begin
                            lane_press[i] <= 1'b1;       // key-up was lost
                        end
                        lane_down[i] <= 1'b1;
                        age[i]       <= 16'd0;
                    end else begin
                        lane_down[i] <= 1'b0;
                        brk_age[i]   <= 16'd0;
                    end
                end else if (lane_down[i] && age[i] > 16'(STALE_MS)) begin
                    lane_down[i] <= 1'b0;                // stuck without repeats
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
