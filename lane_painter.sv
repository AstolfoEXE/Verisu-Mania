// Turns one lane's chart into a few on-screen note slots for the renderer.
//
// A small state machine keeps scanning the next S notes starting at `head`.
// For each one it works out whether the note is on screen (between the spawn
// time and TAIL_MS after the hit time) and where its center is. Notes that
// were hit are hidden; missed notes keep falling until the tail ends.
// Slot k always shows list entry head + k, so the slots stay in time order.
//
// The chart of the selected song starts at memory address `base` and has
// `count` notes; indexes below are relative to the start of that chart.
module lane_painter
    import pulse4_pkg::*;
#(
    parameter int S       = 8,      // notes tracked per lane
    parameter int TAIL_MS = 300,    // keep drawing a note this long after its time
    parameter int PW      = 10      // index / address width
) (
    input  logic               clk,
    input  logic               rst,
    input  logic               restart,       // one-clock pulse: song start
    input  logic signed [31:0] song_time_ms,
    input  logic [2:0]         speed_level,   // see pulse4_pkg::approach_ms

    input  logic [PW-1:0]      base,          // first memory address of this chart
    input  logic [PW-1:0]      count,         // notes in this chart for this lane

    input  logic               hit,           // a note was hit (Perfect or Good)
    input  logic [PW-1:0]      hit_idx,       // chart-relative index of that note

    output logic [PW-1:0]      rom_addr,      // chart ROM port B
    input  logic [19:0]        rom_data,      // valid one clock after rom_addr

    output logic [S-1:0]       slot_valid,
    output logic [S*11-1:0]    slot_y         // 11-bit signed note centers
);
    localparam logic [19:0] CHART_END = 20'hFFFFF;   // also ends the demo chart
    localparam int TRAVEL = HIT_C + NOTE_H/2;        // spawn center = -NOTE_H/2

    // Q16 pixels per ms for one approach time (same table as the scheduler)
    function automatic int q16(input int t);
        return (TRAVEL*65536 + t/2) / t;
    endfunction

    int approach, speed;
    always_comb begin
        approach = approach_ms(speed_level);
        case (speed_level)
            3'd0:    speed = q16(approach_ms(3'd0));
            3'd1:    speed = q16(approach_ms(3'd1));
            3'd2:    speed = q16(approach_ms(3'd2));
            3'd3:    speed = q16(approach_ms(3'd3));
            3'd4:    speed = q16(approach_ms(3'd4));
            3'd5:    speed = q16(approach_ms(3'd5));
            3'd6:    speed = q16(approach_ms(3'd6));
            default: speed = q16(approach_ms(3'd7));
        endcase
    end

    localparam logic [1:0] ST_ADDR = 2'd0;   // present the ROM address
    localparam logic [1:0] ST_EVAL = 2'd1;   // ROM data is valid: decide visibility
    localparam logic [1:0] ST_CALC = 2'd2;   // turn the time difference into Y
    localparam logic [1:0] ST_COPY = 2'd3;   // publish the finished scan

    logic [1:0]       st;
    logic [3:0]       k;                     // slot being worked on
    logic [PW+1:0]    head;                  // first chart entry still on screen
    logic             adv;                   // entry at head has expired
    logic [(1<<PW)-1:0] hit_bits;            // notes that were hit
    logic [S-1:0]     w_valid;
    logic [S*11-1:0]  w_y;
    logic signed [31:0] e_dt;
    logic             e_ok;

    wire [PW+1:0] idx     = head + k;
    wire          in_list = (idx < count);
    wire          is_end  = (rom_data == CHART_END);
    wire signed [31:0] dt_now = $signed({12'd0, rom_data}) - song_time_ms;

    assign rom_addr = base + idx[PW-1:0];

    logic signed [31:0] prod;
    always_comb prod = $signed(e_dt[12:0]) * speed;

    always_ff @(posedge clk) begin
        if (rst || restart) begin
            st         <= ST_ADDR;
            k          <= 4'd0;
            head       <= '0;
            adv        <= 1'b0;
            hit_bits   <= '0;
            w_valid    <= '0;
            w_y        <= '0;
            slot_valid <= '0;
            slot_y     <= '0;
            e_dt       <= 32'sd0;
            e_ok       <= 1'b0;
        end else begin
            if (hit) hit_bits[hit_idx] <= 1'b1;

            case (st)
                ST_ADDR: st <= ST_EVAL;

                ST_EVAL: begin
                    e_dt <= dt_now;
                    e_ok <= in_list && !is_end &&
                            (dt_now <= approach) && (dt_now >= -TAIL_MS) &&
                            !hit_bits[idx[PW-1:0]];
                    if (k == 4'd0)
                        adv <= in_list && !is_end && (dt_now < -TAIL_MS);
                    st <= ST_CALC;
                end

                ST_CALC: begin
                    w_valid[k]        <= e_ok;
                    w_y[11*k +: 11]   <= 11'(HIT_C - (prod >>> 16));
                    if (k == S-1) begin
                        st <= ST_COPY;
                    end else begin
                        k  <= k + 4'd1;
                        st <= ST_ADDR;
                    end
                end

                ST_COPY: begin
                    slot_valid <= w_valid;
                    slot_y     <= w_y;
                    head       <= head + {{(PW+1){1'b0}}, adv};
                    adv        <= 1'b0;
                    k          <= 4'd0;
                    st         <= ST_ADDR;
                end
            endcase
        end
    end
endmodule
