# Verisu Mania

A four-key, osu!mania-style rhythm game written in SystemVerilog for the Digilent Nexys A7-100T (CPE222 final project). Notes fall down four lanes on a 640x480 VGA display. The player hits them with a PS/2 keyboard, and each hit is judged Perfect, Good or Miss. The song audio is streamed from the board's QSPI flash and played on the audio jack. Three songs with Easy, Normal and Hard charts are included.

## Features

- Title, song select, countdown, play, pause (with a 3 s resume countdown) and results screens, driven by one FSM (`game_fsm`).
- Four-lane chart playback with per-lane judging (Perfect within 40 ms, Good within 100 ms, otherwise Miss).
- Score, combo, max combo, accuracy percentage and a grade (S 95%+, A 90%+, B 80%+, C 70%+, otherwise D).
- Settings screen: scroll speed (20 levels), note skin (bar, circle, arrow, diamond) and rebinding of the four lane keys.
- Song audio from the QSPI flash (raw 8-bit mono, 16 kHz) through PWM on the audio jack.
- A PC-side chart tool (`verisu-chart-tool/`) that detects the beats of an audio file and writes Easy, Normal and Hard charts as a SystemVerilog package. It was not used for the charts of the three included songs (see "Songs and charts").

## What you need

- Nexys A7-100T, a VGA monitor, a PS/2 keyboard (USB keyboards work through the board's PS/2 emulation on the USB HID port), and speakers or headphones on the audio jack.
- Vivado with Nexys A7-100T support.
- Optional, to make new charts with the tool: Python 3 and the packages in `verisu-chart-tool/requirements.txt`.

## Controls

| Key | Action |
|---|---|
| D, F, J, K | Lanes 1 to 4 (default, can be rebound) |
| Enter | Start, confirm, continue after a pause |
| BTNU / BTND | Song select: choose song. Settings: choose row |
| BTNL / BTNR | Song select: choose difficulty. Settings: change speed or skin |
| BTNC | Open settings (from song select). In settings: select row, rebind a lane key, or close from BACK |
| Esc | Pause while playing. Back on the song select screen |
| Backspace | Quit to song select from the pause screen |

## Build

1. Create a Vivado project for the Nexys A7-100T part (`xc7a100tcsg324-1`).
2. Add all `.sv` files in the repository root as design sources and set `pulse4_top` as the top module. Do not add `sim/` or `verisu-chart-tool/`.
3. Compile the song packages before `chart_data_pkg.sv`: `chart_ewf_pkg.sv`, `chart_lastremote_pkg.sv` and `chart_heatabnormal_pkg.sv`. In Vivado, move them above `chart_data_pkg.sv` in the compile order if needed.
4. Add the clock IP `ip/clk_wiz_vga.xci` (Clocking Wizard, 100 MHz in, one output at 25.2 MHz for 640x480, active-high `reset`, `locked` output).
5. Add the constraints file `constraint/Nexys-A7-100T-Master.xdc`. It is the Digilent pin file with the pins of `pulse4_top` enabled, and its last lines declare the 100 MHz clock and the pixel clock asynchronous. The `SW[*]` lines in it are not used by the design, so Vivado may warn that no ports match them; the warnings can be ignored.
6. Run synthesis, implementation and generate the bitstream. Program the board.

## Audio in flash

Each song is a raw file of unsigned 8-bit mono samples at 16 kHz, stored in the QSPI flash after the bitstream:

| Song | Flash address |
|---|---|
| 0 Everything Will Freeze | `0x00400000` |
| 1 Last Remote | `0x00800000` |
| 2 Heat Abnormal | `0x00C00000` |

Each slot is 4 MiB, about 262 s. Convert a song with:

```
ffmpeg -i song.mp3 -ac 1 -ar 16000 -f u8 song.raw
```

Then write each `.raw` file to its address with Vivado Hardware Manager (add the board's configuration memory device, then program the file at that offset). The audio files are not in this repository (see "Songs").

## Architecture

```
PS/2 keyboard -> keyboard_input -----------+
BTN* -> button_conditioner -> settings_store, game_fsm
                                           |
song_timer -> chart_engine (per lane: chart_rom, lane_chart_player, lane_painter)
                 |   judge_serializer -> score_combo -> div_u32 (accuracy)
                 |                                     |
        100 MHz clock domain                           v
        ---------------------- snapshot_cdc -----------------------
        pixel clock domain (clk_wiz_vga, 25.2 MHz)
simple_480p -> playfield / note_field / text / hud / menu / results / settings renderers -> VGA
flash_audio_reader (QSPI) -> pwm_audio -> audio jack
```

The game logic runs at 100 MHz. The video runs on the pixel clock from `clk_wiz_vga`. State goes to the pixel domain through `snapshot_cdc`, and the held-key state goes through a two-flop synchronizer. One-clock pulses are never sent across directly.

## Source files

| File | Role |
|---|---|
| `pulse4_top.sv` | Top level |
| `pulse4_pkg.sv` | Layout constants, scroll speeds, default keys |
| `game_fsm.sv` | Screen flow FSM (title, select, countdown, playing, paused, resume, results) |
| `song_table.sv`, `song_timer.sv` | Song names, BPM, length; signed millisecond song time with preroll |
| `ps2_receiver.sv`, `scan_decoder.sv`, `key_tracker.sv`, `keyboard_input.sv` | Keyboard chain |
| `button_conditioner.sv`, `settings_store.sv`, `keybind_capture.sv`, `settings_renderer.sv` | Buttons and settings menu |
| `chart_engine.sv`, `chart_rom.sv`, `lane_chart_player.sv`, `lane_painter.sv`, `lane_judge.sv`, `judge_serializer.sv` | Chart playback, judging and on-screen note slots |
| `chart_data_pkg.sv`, `chart_ewf_pkg.sv`, `chart_lastremote_pkg.sv`, `chart_heatabnormal_pkg.sv` | Chart data (see `docs/chart_format.md`) |
| `score_combo.sv`, `div_u32.sv`, `bin2bcd.sv`, `num_pkg.sv` | Score, combo, accuracy, number formatting |
| `simple_480p.sv`, `playfield_renderer.sv`, `note_field.sv`, `note_renderer.sv`, `shape_pkg.sv` | Video timing, playfield and notes |
| `font_pkg.sv`, `text_line.sv`, `hud_renderer.sv`, `menu_renderer.sv`, `results_renderer.sv` | Text and screens |
| `snapshot_cdc.sv` | Multi-bit clock-domain crossing |
| `flash_audio_reader.sv`, `pwm_audio.sv` | QSPI flash read and PWM audio |
| `single_note_scheduler.sv`, `chart_demo_pkg.sv` | Test note and demo chart (used by the testbenches) |
| `constraint/Nexys-A7-100T-Master.xdc` | Pin constraints, 100 MHz clock and the asynchronous clock groups |
| `ip/clk_wiz_vga.xci` | Clocking Wizard IP (25.2 MHz pixel clock) |
| `sim/` | Testbenches |
| `verisu-chart-tool/` | PC-side chart generator and previewer |
| `docs/chart_format.md` | Chart data format |

## Songs and charts

| Song | BPM | Length | Notes (Easy / Normal / Hard) |
|---|---|---|---|
| Everything Will Freeze | 120 | 198 s | about 350 / 650 / 900 per minute |
| Last Remote | 78 | 242 s | 1,206 / 2,613 / 3,613 |
| Heat Abnormal | 91 | 242 s | 917 / 1,636 / 3,111 |

### How the charts were made

The charts of the three included songs were **not** made by the Python chart tool in this repository. The tool's output was not good enough, so the charts were generated by an AI assistant, Perplexity, instead. It analysed each song's audio with its own scripts: it fitted a beat grid to the audio, picked notes on a 32nd-note grid from the onset strength, and chose lanes from the spectrum. For Last Remote it also weighted note density by the loudness of the song, so the quiet intro and outro get few notes.

The AI-made charts use the same package layout as the tool's output (`docs/chart_format.md`), so charts from the tool can be used the same way. Normal and Hard density follows Everything Will Freeze (about 650 and 900 notes per minute). Heat Abnormal's Easy and Normal were not tuned to those targets.

## Simulation

Add the files in `sim/` as simulation sources and run the testbench you need. Check the simulator console for the result of each one.

| Testbench | Checks |
|---|---|
| `tb_lane_judge` | Timing windows, boundaries, ignored early presses, one result per note |
| `tb_chart_engine`, `tb_chart_multi` | Chart playback and judging for the demo chart and the multi-song data |
| `tb_phase4_fsm_song_table`, `tb_menu_flow` | Screen FSM, song table and menu flow |
| `tb_score_combo`, `tb_div_u32`, `tb_bin2bcd`, `tb_num_pkg`, `tb_hud_layout` | Score and number formatting, HUD layout |
| `tb_text_line`, `tb_shape` | Text glyphs, circle, arrow and diamond coverage |
| `tb_settings_score`, `tb_pulse4_integration` | Settings, and PS/2 frames in through the results screen and a restart |
| `tb_flash_audio` | QSPI flash reader |

`clk_wiz_vga_sim.sv` is a simulation stand-in for the clock IP.

## References and third-party material

- Digilent Nexys A7 reference manual and master XDC (pins, VGA, PS/2, QSPI flash).
- AMD Xilinx Clocking Wizard IP and `STARTUPE2` primitive (7 Series Configuration User Guide, UG470).
- Project F, "Beginning FPGA Graphics" (https://projectf.io/posts/fpga-graphics/): the 640x480 at 60 Hz display timing and the `simple_480p` module (`simple_480p.sv`). Project F designs are released under the MIT licence.
- PS/2 keyboard protocol, 11-bit frames with odd parity (`ps2_receiver.sv`).
- Infineon/Spansion S25FL128S datasheet, READ command 0x03 (`flash_audio_reader.sv`).
- osu!mania (game idea and rules only, no code or assets).
- Charts of the included songs: generated by an AI assistant (Perplexity), not by the repository's chart tool.
- Chart tool dependencies (not used for the shipped charts): librosa 0.11.0, numpy 2.2.6, pygame 2.6.1 (see `verisu-chart-tool/requirements.txt`).

## Songs

The song audio is not in this repository. All rights belong to the artists, and the audio is used only for this course project.

- Everything Will Freeze: UNDEAD CORPORATION (artist Pinetree), album Bokun (Tyrant), arrangement of ZUN's Flowering Night. Source: https://youtu.be/lkicMsn-s_8
- Last Remote: CROW'S CLAW arrangement, album Over The Rainbow, of ZUN's original (Touhou 11). Source: https://youtu.be/5R_I2e1QJNs
- Heat Abnormal: cover by 25-ji, Nightcord de. (Nightcord at 25:00, Project SEKAI) of the song by Iyowa, from SEKAI ALBUM vol.3. Source: https://youtu.be/Han5r8xiKRA

## Team

| Name | Student ID | Responsibilities |
|---|---|---|
| Thas Tosthammarat | 68070503426 | Playfield renderer, keyboard input, note judgement, song timer, note rendering; integration, debugging and testing |
| Theerapas Charienchitswad | 68070503429 | Game FSM, song table, difficulty row |
| Nanthapat Nanthapaiboon | 68070503432 | Settings screen, demonstration video |
| Nartthawat Chomchoochuen | 68070503433 | Python chart generator tool |
| Rachanont Rungroj | 68070503451 | Score, combo, HUD, results screen |
