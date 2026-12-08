// Checks the package that chart_compiler.py generated for a song.
// Compile it together with the generated file and name the package with a
// define, for example:  -d SONG_PKG=chart_mysong_pkg
module test_chart_pkg;

    import `SONG_PKG::*;

    int total;
    int previous_time;
    int current_time;

    initial begin
        $display("================================");
        $display("CHART PACKAGE TEST");
        $display("================================");

        for (int d = 0; d < 3; d++) begin

            total = 0;

            case (d)
                0: $display("\nTesting EASY");
                1: $display("\nTesting NORMAL");
                default: $display("\nTesting HARD");
            endcase

            for (int lane = 0; lane < 4; lane++) begin

                int base;
                int count;

                base = song_base(d, lane);
                count = song_count(d, lane);

                if (base < 0 || count < 0)
                    $fatal(1, "Invalid base/count");

                if (base + count > song_len(lane))
                    $fatal(1, "Lane %0d boundary error", lane);

                total += count;
                previous_time = -1;

                for (int i = 0; i < count; i++) begin

                    current_time = int'(song_time(lane, base + i));

                    if (current_time < 2000)
                        $fatal(1, "Timestamp below minimum");

                    if (current_time > 1048575)
                        $fatal(1, "Timestamp exceeds 20-bit limit");

                    if (current_time < previous_time)
                        $fatal(1, "Notes are not sorted");

                    if (previous_time >= 0 &&
                        current_time - previous_time < 150)
                        $fatal(1, "Notes are too close");

                    previous_time = current_time;
                end

                $display("Lane %0d: %0d notes - PASS", lane, count);
            end

            if (total <= 0)
                $fatal(1, "Chart %0d contains no notes", d);

            $display("Chart %0d: %0d notes - PASS", d, total);
        end

        $display("\n================================");
        $display("ALL CHART TESTS PASSED!");
        $display("================================");

        $finish;
    end

endmodule
