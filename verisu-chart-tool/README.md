# Verisu chart tool

Generates Easy, Normal and Hard charts for one song and compiles them into a
SystemVerilog package. The charts can also be made by hand or by another
generator: any three CSV files in the format below can be compiled.

## Input

An audio file (MP3 or WAV): `python main.py audio/song.mp3`. The file name
without its extension is the song name; every file below uses it.

## Output

| File | Content |
|---|---|
| `charts/<song>_beats.csv` | detected beats, column `time_ms` |
| `charts/<song>_easy.csv`, `_normal.csv`, `_hard.csv` | notes, columns `time_ms,lane` (lane 0 to 3), time 0 = start of the audio file |
| `output/chart_<song>_pkg.sv` | package `chart_<song>_pkg` with the note times of all three charts |

`chart_compiler.py <song>` alone (steps 3 and 4 need the three chart CSVs)
rebuilds the package from existing charts.

## The package

One list of note times per lane, the three charts back to back. Functions:

- `song_time(lane, a)`: note time in ms at entry `a` of the lane's list
- `song_len(lane)`: length of the lane's list
- `song_base(d, lane)` / `song_count(d, lane)`: start and length of chart `d`
  (0 Easy, 1 Normal, 2 Hard) inside that list

Limits: at most 1,023 notes per lane in one chart and 2,000 per lane for the
whole song (the game memory holds 4,096 per lane for all songs together).

## Putting a song into the game

1. Copy `output/chart_<song>_pkg.sv` next to `chart_data_pkg.sv` and add it to
   the Vivado project (it has to be compiled before `chart_data_pkg`).
2. Let `chart_data_pkg` append the list to its lane data and map the song's
   slots (`song * 3 + difficulty`) to `song_base()` / `song_count()`. See
   `chart_ewf_pkg` and how `chart_data_pkg` uses it for a working example.
3. Update `song_table.sv` and `menu_renderer.sv` with the title, BPM and length.
4. Convert the audio (`ffmpeg -i song.mp3 -ac 1 -ar 16000 -f u8 song.raw`) and
   flash it at the song's slot address (`0x00400000`, `0x00800000` or
   `0x00C00000`).

`test_chart_pkg.sv` checks a generated package in simulation (see the comment
at its top). `chart_previewer.py <song>` plays the charts on the PC.
