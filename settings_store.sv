// Settings registers and menu control. Center opens the screen. Inside it:
// Up/Down pick a row, Left/Right change speed or skin, Center on a lane row
// starts (or cancels) rebinding, and Center on BACK closes the screen.
module settings_store
    import pulse4_pkg::*;
(
    input  logic        clk,
    input  logic        rst,          // power-on reset only
    input  logic        btn_up, btn_down, btn_left, btn_right, btn_center,
    input  logic        ev_valid,
    input  logic [7:0]  ev_code,
    input  logic        ev_ext,
    input  logic        ev_break,

    output logic        open,         // settings screen is showing
    output logic [2:0]  menu_row,
    output logic [4:0]  speed_level,  // 0 .. SPEED_LEVELS-1
    output logic [1:0]  skin,
    output logic [31:0] keybinds,
    output logic        waiting_key,
    output logic        rejected
);
    wire       on_key_row = (menu_row >= ROW_KEY1) && (menu_row < ROW_BACK);
    wire [1:0] lane       = 2'(menu_row - ROW_KEY1);
    wire       start_cap  = open && btn_center && on_key_row && !waiting_key;
    wire       cancel_cap = !open || (waiting_key && btn_center);
    logic      bind_we;

    keybind_capture capture (
        .clk(clk), .rst(rst), .start(start_cap), .cancel(cancel_cap), .lane(lane),
        .ev_valid(ev_valid), .ev_code(ev_code),
        .ev_ext(ev_ext), .ev_break(ev_break),
        .keybinds(keybinds),
        .waiting(waiting_key), .rejected(rejected), .bind_we(bind_we)
    );

    always_ff @(posedge clk) begin
        if (rst) begin
            open        <= 1'b0;
            menu_row    <= ROW_SPEED;
            speed_level <= SPEED_DEFAULT;
            skin        <= SKIN_CIRCLE;
            keybinds    <= DEFAULT_BINDS;
        end else if (!open) begin
            if (btn_center) begin
                open     <= 1'b1;
                menu_row <= ROW_SPEED;
            end
        end else begin
            if (bind_we) keybinds[8*lane +: 8] <= ev_code;

            if (!waiting_key) begin                      // menu locks while rebinding
                if (btn_center) begin
                    if (menu_row == ROW_BACK) open <= 1'b0;
                end else if (btn_up) begin
                    menu_row <= (menu_row == ROW_SPEED) ? ROW_BACK : menu_row - 3'd1;
                end else if (btn_down) begin
                    menu_row <= (menu_row == ROW_BACK) ? ROW_SPEED : menu_row + 3'd1;
                end else if (menu_row == ROW_SPEED) begin
                    if (btn_right && speed_level != 5'(SPEED_LEVELS - 1)) speed_level <= speed_level + 5'd1;
                    if (btn_left  && speed_level != 5'd0)                 speed_level <= speed_level - 5'd1;
                end else if (menu_row == ROW_SKIN) begin
                    if (btn_right) skin <= skin + 2'd1;
                    if (btn_left)  skin <= skin - 2'd1;
                end
            end
        end
    end
endmodule
