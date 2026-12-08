
module test_chart_pkg;

    import chart_data_pkg::*;

    int total;
    int previous_time;
    int current_time;

    initial begin
        $display("================================");
        $display("CHART PACKAGE TEST");
        $display("================================");

        if (NUM_SLOTS != 3)
            $fatal(1, "Expected 3 slots, got %0d", NUM_SLOTS);

        for (int slot = 0; slot < NUM_SLOTS; slot++) begin

            total = 0;

            case (slot)
                0: $display("\nTesting EASY");
                1: $display("\nTesting NORMAL");
                2: $display("\nTesting HARD");
                default: $fatal(1, "Invalid slot");
            endcase

            for (int lane = 0; lane < 4; lane++) begin

                int base;
                int count;

                base = chart_base(slot, lane);
                count = chart_count(slot, lane);

                if (base < 0 || count < 0)
                    $fatal(1, "Invalid base/count");

                case (lane)
                    0: if (base + count > L0_N)
                           $fatal(1, "Lane 0 boundary error");
                    1: if (base + count > L1_N)
                           $fatal(1, "Lane 1 boundary error");
                    2: if (base + count > L2_N)
                           $fatal(1, "Lane 2 boundary error");
                    3: if (base + count > L3_N)
                           $fatal(1, "Lane 3 boundary error");
                endcase

                total += count;
                previous_time = -1;

                for (int i = 0; i < count; i++) begin

                    current_time = int'(lane_time(lane, base + i));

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

                $display(
                    "Lane %0d: %0d notes - PASS",
                    lane,
                    count
                );
            end

            if (total <= 0)
                $fatal(1, "Slot %0d contains no notes", slot);

            $display(
                "Slot %0d: %0d notes - PASS",
                slot,
                total
            );
        end

        $display("\n================================");
        $display("ALL CHART TESTS PASSED!");
        $display("================================");

        $finish;
    end

endmodule
