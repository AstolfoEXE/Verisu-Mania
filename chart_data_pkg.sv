// Chart data for every song and difficulty. THIS FILE IS WRITTEN BY THE CHART TOOL;
// the version in the repo is a hand-made sample (see docs/chart_format.md).
//
// Layout: one memory per lane. All charts of that lane sit back to back, and a
// chart is found through chart_base() / chart_count() with
//     slot = song * 3 + difficulty     (difficulty 0 = Easy, 1 = Normal, 2 = Hard)
// Times are in ms, ascending inside a chart, and need no end marker: the
// hardware stops after chart_count() notes. A lane may have 0 notes.
//
// Sample content: slot 0 is the 12-note example from the chart tool's CSV
// format; slots 1..8 all point at the hand-written 22-note demo chart.
package chart_data_pkg;
    localparam int ADDR_W    = 10;               // up to 1024 notes per lane
    localparam int DEPTH     = 1 << ADDR_W;
    localparam int NUM_SLOTS = 9;

    function automatic logic [19:0] lane0_time(input int a);
        case (a)
            0: return 20'd2113;
            1: return 20'd4110;
            2: return 20'd6107;
            3: return 20'd2000;
            4: return 20'd4000;
            5: return 20'd6000;
            6: return 20'd9500;
            7: return 20'd10000;
            default: return 20'd0;
        endcase
    endfunction

    function automatic logic [19:0] lane1_time(input int a);
        case (a)
            0: return 20'd2624;
            1: return 20'd4621;
            2: return 20'd6618;
            3: return 20'd2500;
            4: return 20'd4500;
            5: return 20'd5500;
            6: return 20'd6500;
            7: return 20'd9000;
            8: return 20'd10000;
            default: return 20'd0;
        endcase
    endfunction

    function automatic logic [19:0] lane2_time(input int a);
        case (a)
            0: return 20'd3111;
            1: return 20'd5108;
            2: return 20'd7105;
            3: return 20'd3000;
            4: return 20'd5000;
            5: return 20'd5500;
            6: return 20'd7000;
            7: return 20'd8500;
            8: return 20'd10000;
            default: return 20'd0;
        endcase
    endfunction

    function automatic logic [19:0] lane3_time(input int a);
        case (a)
            0: return 20'd3622;
            1: return 20'd5619;
            2: return 20'd7616;
            3: return 20'd3500;
            4: return 20'd4000;
            5: return 20'd7500;
            6: return 20'd8000;
            7: return 20'd10000;
            default: return 20'd0;
        endcase
    endfunction

    function automatic logic [19:0] lane_time(input int lane, input int a);
        case (lane)
            0:       return lane0_time(a);
            1:       return lane1_time(a);
            2:       return lane2_time(a);
            default: return lane3_time(a);
        endcase
    endfunction

    // slot 0 = the sample chart, every other slot = the demo chart after it
    function automatic int chart_base(input int slot, input int lane);
        return (slot == 0) ? 0 : 3;
    endfunction

    function automatic int chart_count(input int slot, input int lane);
        if (slot == 0) return 3;
        case (lane)
            0:       return 5;
            1:       return 6;
            2:       return 6;
            default: return 5;
        endcase
    endfunction

endpackage
