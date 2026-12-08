`timescale 1ns / 1ps

module song_table #(
    parameter int ADDR_W = 10
)(
    input  logic [1:0]        sel_song,     // 0..2
    input  logic [1:0]        sel_diff,     // 0: Easy, 1: Normal, 2: Hard

    output logic [31:0]       song_len_ms,  // Total song duration in ms
    output logic [127:0]      song_title,   // 16-char ASCII title
    output logic [63:0]       song_bpm_str, // 8-char ASCII BPM label
    output logic [63:0]       diff_str,     // 8-char ASCII difficulty label

    // Per-lane slice bounds in unified chart BRAM (not used any more)
    output logic [ADDR_W-1:0] base_addr [0:3],
    output logic [ADDR_W-1:0] note_cnt  [0:3]
);

    always_comb begin
        case (sel_diff)
            2'd0:    diff_str = "EASY    ";
            2'd1:    diff_str = "NORMAL  ";
            2'd2:    diff_str = "HARD    ";
            default: diff_str = "NORMAL  ";
        endcase
    end

    always_comb begin
        song_title   = "UNKNOWN         ";
        song_bpm_str = "120 BPM ";
        song_len_ms  = 32'd20000;
        for (int i = 0; i < 4; i++) begin
            base_addr[i] = '0;
            note_cnt[i]  = '0;
        end

        case ({sel_song, sel_diff})
            // ====== SONG 0: EVERYTHING WILL FREEZE (198s, generated charts) ======
            {2'd0, 2'd0}: begin // Easy
                song_title   = "EVERYTHING WILL ";
                song_bpm_str = "120 BPM ";
                song_len_ms  = 32'd198000;
            end
            {2'd0, 2'd1}: begin // Normal
                song_title   = "EVERYTHING WILL ";
                song_bpm_str = "120 BPM ";
                song_len_ms  = 32'd198000;
            end
            {2'd0, 2'd2}: begin // Hard
                song_title   = "EVERYTHING WILL ";
                song_bpm_str = "120 BPM ";
                song_len_ms  = 32'd198000;
            end

            // ============ SONG 1: BLACK KNIGHT (144s, generated charts) =====
            {2'd1, 2'd0}: begin // Easy
                song_title   = "BLACK KNIGHT    ";
                song_bpm_str = "113 BPM ";
                song_len_ms  = 32'd144000;
            end
            {2'd1, 2'd1}: begin // Normal
                song_title   = "BLACK KNIGHT    ";
                song_bpm_str = "113 BPM ";
                song_len_ms  = 32'd144000;
            end
            {2'd1, 2'd2}: begin // Hard
                song_title   = "BLACK KNIGHT    ";
                song_bpm_str = "113 BPM ";
                song_len_ms  = 32'd144000;
            end

            // ======== SONG 2: HEAT ABNORMAL (242s, generated charts) ========
            {2'd2, 2'd0}: begin // Easy
                song_title   = "HEAT ABNORMAL   ";
                song_bpm_str = "91 BPM  ";
                song_len_ms  = 32'd242000;
            end
            {2'd2, 2'd1}: begin // Normal
                song_title   = "HEAT ABNORMAL   ";
                song_bpm_str = "91 BPM  ";
                song_len_ms  = 32'd242000;
            end
            {2'd2, 2'd2}: begin // Hard
                song_title   = "HEAT ABNORMAL   ";
                song_bpm_str = "91 BPM  ";
                song_len_ms  = 32'd242000;
            end

            default: ;
        endcase
    end

endmodule
