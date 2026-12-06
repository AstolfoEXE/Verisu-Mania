# Verisu Mania

A four-key, osu!mania-style rhythm game in SystemVerilog for the Digilent Nexys A7 (CPE222 final project). Notes fall down four lanes on a 640x480 VGA display, the player hits them with a PS/2 keyboard, and each hit is judged Perfect, Good, or Miss.

## Controls

| Key | Action |
|---|---|
| D, F, J, K | Lanes 1 to 4 |
| Enter | Start / restart |
| BTNC | Open settings (stops the song) |
| BTNU / BTND | Settings: pick a row |
| BTNL / BTNR | Settings: change speed or skin |
| BTNC on a lane row | Rebind: press a letter or digit, or BTNC to cancel |
| BTNC on BACK | Close settings |

D, F, J, K are the default lane keys.

## Status

| Phase | State |
|---|---|
| PS/2 keyboard, VGA playfield, song timer | Done |
| Single-note scheduler and `lane_judge` | Done |
| Text renderer, on-screen judgment, LED feedback | Done (needs hardware check) |
| Chart playback, four-lane judging | Planned |
| Score, combo, HUD, results screen | Done (needs hardware check) |
| Settings (speed, keybinds, skins) | Done (needs hardware check) |
| Song select | Planned |
| Audio and PC-side chart generator | Planned |

## Architecture

- 100 MHz domain: keyboard, `song_timer`, scheduler, `lane_judge`, score and combo.
- Pixel domain (from `clk_wiz_vga`): `simple_480p`, playfield, notes, text.
- State goes to the pixel domain through `snapshot_cdc`. Per-lane held state goes through a two-flop synchronizer. One-clock event pulses are never sent across directly.

| File | Role |
|---|---|
| `pulse4_top.sv` | Top level |
| `pulse4_pkg.sv` | Layout constants |
| `ps2_receiver.sv`, `scan_decoder.sv`, `key_tracker.sv`, `keyboard_input.sv` | Keyboard chain |
| `song_timer.sv` | Signed millisecond song time with preroll |
| `single_note_scheduler.sv` | Test note position (replaced by chart playback later) |
| `lane_judge.sv` | Perfect (40 ms), Good (100 ms), Miss timing judge |
| `simple_480p.sv`, `playfield_renderer.sv`, `note_renderer.sv` | Video |
| `font_pkg.sv`, `text_line.sv` | 8x8 text rendering |
| `button_conditioner.sv`, `settings_store.sv`, `keybind_capture.sv`, `settings_renderer.sv` | Settings menu |
| `score_combo.sv` | Score, combo, max combo, hit counts, accuracy terms |
| `div_u32.sv` | Restoring divider for the accuracy percentage |
| `bin2bcd.sv` | Binary to packed BCD for the on-screen numbers |
| `num_pkg.sv` | Number and grade formatting helpers |
| `hud_renderer.sv` | Score and combo panel in the left margin |
| `results_renderer.sv` | End-of-song summary screen |
| `snapshot_cdc.sv` | Multi-bit state crossing |
| `sim/` | Testbenches |

## Build

1. Create a Vivado project for the Nexys A7 FPGA part and add all `.sv` files (not `sim/`).
2. Add the Clocking Wizard IP named `clk_wiz_vga` with a 100 MHz input, one output near 25 MHz for 640x480, an active-high `reset` port, and a `locked` output. TODO: record the exact settings used.
3. Add the Nexys A7 constraints for `CLK100MHZ`, `PS2_CLK`, `PS2_DATA`, `VGA_*`, `LED`, and the five buttons (`constraints_buttons.xdc`). TODO: add the `.xdc` file to this repository.
4. Generate the bitstream and program the board.

## Simulation

Add the `sim/` files as simulation sources and run:

- `tb_lane_judge`: timing windows, boundaries, ignored early presses, and single result per note.
- `tb_text_line`: glyph pixel counts and spot checks.
- `tb_shape`: circle, arrow and diamond coverage and symmetry.
- `tb_settings`: menu, rebinding and all scroll speeds.
- `tb_score_combo`: Perfect/Good/Miss values, combo reset, hit counts, accuracy terms.
- `tb_bin2bcd`: double-dabble output for a set of values.
- `tb_div_u32`: division results, remainders and the divide-by-zero guard.
- `tb_num_pkg`: digit strings, right alignment, percentages and grade letters.
- `tb_hud_layout`: every HUD pixel lands in the left margin.
- `tb_pulse4_integration`: PS/2 frames in, one Perfect out, then the results screen and a restart.
- `tb_settings_score`: score kept across the settings screen, presses ignored while it is open, clean restart after it.

Each testbench prints `PASS` or `FAILED`.

## References

TODO: list every third-party source used (VGA timing, PS/2 keyboard examples, fonts) and its license.

## Team

TODO: names and IDs.
