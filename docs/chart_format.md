# Chart format

This is the contract between the chart tool (PC side) and the FPGA design.

## 1. CSV, written by the chart tool

One file per song and difficulty, for example `charts/cyber_drift_hard.csv`.

```
time_ms,lane
2113,0
2624,1
3111,2
3622,3
4110,0
4621,1
5108,2
5619,3
6107,0
6618,1
7105,2
7616,3
```

- `time_ms`: when the note must be hit, in milliseconds from the start of the song (the hardware clock starts at the end of the countdown).
- `lane`: 0 to 3, which are the four keys from left to right.
- Rows are sorted by time. A chord is two rows with the same time and different lanes.
- Two notes in the same lane must not share a time. Keep same-lane notes at least about 150 ms apart: the judge accepts a press within 100 ms of the note, so closer notes overlap.
- Leave the first note at 2000 ms or later so the player has time to see it.
- At most 1023 notes per lane in total, counting all songs and difficulties together.

## 2. `chart_data_pkg.sv`, written by the chart tool

The tool converts all CSV files into one SystemVerilog package. The hardware only needs these items, so the tool is free to generate them in any style:

| Item | Meaning |
|---|---|
| `ADDR_W` | Address width of the lane memories, 10 (1024 entries per lane) |
| `lane_time(lane, addr)` | Note time in ms (20 bits) stored at that address of that lane |
| `chart_base(slot, lane)` | Address of the first note of the chart in that lane |
| `chart_count(slot, lane)` | Number of notes of the chart in that lane (may be 0) |

`slot = song * 3 + difficulty`. Songs are numbered in the order of `song_table`: 0 Tutorial Pulse, 1 Cyber Drift, 2 Overdrive. Difficulty is 0 Easy, 1 Normal, 2 Hard.

Charts of one lane are stored one after another. For each chart, take the notes of that lane from the CSV, keep their time order, and append them at the next free address; `chart_base` is where they start and `chart_count` is how many there are. No end marker is needed.

The file `chart_data_pkg.sv` in the repo is a hand-made sample: slot 0 is the CSV example above, and slots 1 to 8 all point at the demo chart stored after it. The chart tool replaces it.

## 3. Hardware side

`chart_engine` with `MULTI = 1` takes `song_base` and `song_count` (lane l in bits `[ADDR_W*l +: ADDR_W]`) from `chart_base(slot, l)` and `chart_count(slot, l)`. With `MULTI = 0` (default) it plays the demo chart in `chart_demo_pkg` and ignores them. `base_addr` and `note_cnt` in `song_table` are no longer used.

Test with `sim/tb_chart_multi.sv`.
