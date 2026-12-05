// Hand-written demo chart: 120 BPM, one beat = 500 ms, first note at 2000 ms.
// One sorted list of note times (ms) per lane, padded with CHART_END.
// Rules for any chart: times ascending, no duplicate time within a lane,
// and every list ends with at least one CHART_END entry.
// Lanes: 0 = D, 1 = F, 2 = J, 3 = K.
package chart_demo_pkg;
    localparam int          MAXN      = 8;
    localparam int          AW        = 3;          // $clog2(MAXN)
    localparam logic [19:0] CHART_END = 20'hFFFFF;

    localparam logic [19:0] LANE0 [MAXN] = '{
        20'd2000, 20'd4000, 20'd6000, 20'd9500, 20'd10000,
        CHART_END, CHART_END, CHART_END
    };
    localparam logic [19:0] LANE1 [MAXN] = '{
        20'd2500, 20'd4500, 20'd5500, 20'd6500, 20'd9000, 20'd10000,
        CHART_END, CHART_END
    };
    localparam logic [19:0] LANE2 [MAXN] = '{
        20'd3000, 20'd5000, 20'd5500, 20'd7000, 20'd8500, 20'd10000,
        CHART_END, CHART_END
    };
    localparam logic [19:0] LANE3 [MAXN] = '{
        20'd3500, 20'd4000, 20'd7500, 20'd8000, 20'd10000,
        CHART_END, CHART_END, CHART_END
    };

    function automatic logic [19:0] chart_time(input int lane, input int idx);
        case (lane)
            0:       return LANE0[idx];
            1:       return LANE1[idx];
            2:       return LANE2[idx];
            default: return LANE3[idx];
        endcase
    endfunction
endpackage
