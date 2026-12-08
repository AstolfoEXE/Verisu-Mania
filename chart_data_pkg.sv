// Chart data for every song and difficulty. Assembled by hand from the song
// packages (see docs/chart_format.md).
//
// Layout: one memory per lane. All charts of that lane sit back to back, and a
// chart is found through chart_base() / chart_count() with
//     slot = song * 3 + difficulty     (difficulty 0 = Easy, 1 = Normal, 2 = Hard)
// Times are in ms, ascending inside a chart, and need no end marker: the
// hardware stops after chart_count() notes. A lane may have 0 notes.
//
// Content of the memory of a lane, in this order:
//   Everything Will Freeze   chart_ewf_pkg                  slots 0..2 (song 0)
//   Black Knight             chart_blackknightlindamea_pkg  slots 3..5 (song 1)
//   Heat Abnormal            chart_heatabnormal_pkg         slots 6..8 (song 2)
// The three song packages have to be compiled before this one.
package chart_data_pkg;
    localparam int ADDR_W    = 12;               // up to 4096 notes per lane
    localparam int DEPTH     = 1 << ADDR_W;
    localparam int NUM_SLOTS = 9;

    // First address of each song in the memory of a lane
    function automatic int ewf_start(input int lane);
        return 0;
    endfunction

    function automatic int bk_start(input int lane);
        return chart_ewf_pkg::ewf_len(lane);
    endfunction

    function automatic int heat_start(input int lane);
        return chart_ewf_pkg::ewf_len(lane) + chart_blackknightlindamea_pkg::song_len(lane);
    endfunction

    function automatic logic [19:0] lane_time(input int lane, input int a);
        if (a < 0)                    return 20'd0;
        else if (a < bk_start(lane))  return chart_ewf_pkg::ewf_time(lane, a - ewf_start(lane));
        else if (a < heat_start(lane)) return chart_blackknightlindamea_pkg::song_time(lane, a - bk_start(lane));
        else                          return chart_heatabnormal_pkg::song_time(lane, a - heat_start(lane));
    endfunction

    function automatic int chart_base(input int slot, input int lane);
        case (slot)
            0, 1, 2: return ewf_start(lane) + chart_ewf_pkg::ewf_base(slot, lane);
            3, 4, 5: return bk_start(lane) + chart_blackknightlindamea_pkg::song_base(slot - 3, lane);
            6, 7, 8: return heat_start(lane) + chart_heatabnormal_pkg::song_base(slot - 6, lane);
            default: return 0;
        endcase
    endfunction

    function automatic int chart_count(input int slot, input int lane);
        case (slot)
            0, 1, 2: return chart_ewf_pkg::ewf_count(slot, lane);
            3, 4, 5: return chart_blackknightlindamea_pkg::song_count(slot - 3, lane);
            6, 7, 8: return chart_heatabnormal_pkg::song_count(slot - 6, lane);
            default: return 0;
        endcase
    endfunction

endpackage
