from pathlib import Path
import argparse
import csv
import re


PROJECT_DIR = Path(__file__).resolve().parent
CHARTS_DIR = PROJECT_DIR / "charts"
OUTPUT_DIR = PROJECT_DIR / "output"

DIFFICULTIES = ("easy", "normal", "hard")

MIN_NOTE_TIME_MS = 2000
MIN_NOTE_SPACING_MS = 150
MAX_NOTE_TIME_MS = (1 << 20) - 1

# One chart, one lane (same limit as chart_validator.py).
MAX_NOTES_PER_CHART_LANE = 1023

# All three charts of the song in one lane. The game memory has 4096 entries
# per lane and is shared by all songs, so one song may use at most this many.
MAX_NOTES_PER_LANE = 2000

NUM_LANES = 4
NUM_SLOTS = len(DIFFICULTIES)


def package_identifier(song_name):
    """Lower-case SystemVerilog-safe name made from the song name."""
    ident = re.sub(r"[^0-9a-zA-Z]+", "_", song_name).strip("_").lower()

    if not ident:
        ident = "song"

    if ident[0].isdigit():
        ident = "s_" + ident

    return ident


def load_chart(csv_path):
    notes = []

    with csv_path.open("r", newline="", encoding="utf-8") as file:
        reader = csv.DictReader(file)

        if reader.fieldnames != ["time_ms", "lane"]:
            raise ValueError(
                f"{csv_path.name}: Expected CSV columns: time_ms,lane"
            )

        for row_number, row in enumerate(reader, start=2):
            try:
                time_ms = int(row["time_ms"])
                lane = int(row["lane"])
            except (ValueError, TypeError):
                raise ValueError(
                    f"{csv_path.name}: Invalid data at row {row_number}."
                )

            notes.append((time_ms, lane))

    if not notes:
        raise ValueError(f"{csv_path.name}: Chart contains no notes.")

    return notes


def validate_chart(notes, filename):
    errors = []
    lane_counts = [0] * NUM_LANES
    last_lane_time = [None] * NUM_LANES
    previous_time = None

    for index, (time_ms, lane) in enumerate(notes, start=1):
        if not MIN_NOTE_TIME_MS <= time_ms <= MAX_NOTE_TIME_MS:
            errors.append(
                f"{filename}: Note {index} has an invalid timestamp "
                f"({time_ms} ms). Allowed range: "
                f"{MIN_NOTE_TIME_MS}-{MAX_NOTE_TIME_MS} ms."
            )

        if previous_time is not None and time_ms < previous_time:
            errors.append(f"{filename}: Notes are not sorted by timestamp.")

        previous_time = time_ms

        if not 0 <= lane < NUM_LANES:
            errors.append(
                f"{filename}: Note {index} has invalid lane {lane}."
            )
            continue

        lane_counts[lane] += 1

        previous_lane_time = last_lane_time[lane]

        if previous_lane_time is not None:
            spacing = time_ms - previous_lane_time

            if spacing < MIN_NOTE_SPACING_MS:
                errors.append(
                    f"{filename}: Lane {lane} notes are too close "
                    f"({spacing} ms; minimum {MIN_NOTE_SPACING_MS} ms)."
                )

        last_lane_time[lane] = time_ms

    for lane, count in enumerate(lane_counts):
        if count > MAX_NOTES_PER_CHART_LANE:
            errors.append(
                f"{filename}: Lane {lane} exceeds the chart limit "
                f"({count}/{MAX_NOTES_PER_CHART_LANE})."
            )

    return errors


def compile_charts(song_name):
    lane_memory = [[] for _ in range(NUM_LANES)]
    chart_base = [[0] * NUM_LANES for _ in range(NUM_SLOTS)]
    chart_count = [[0] * NUM_LANES for _ in range(NUM_SLOTS)]

    for slot, difficulty in enumerate(DIFFICULTIES):
        filename = f"{song_name}_{difficulty}.csv"
        csv_path = CHARTS_DIR / filename

        if not csv_path.is_file():
            raise FileNotFoundError(f"Required chart not found: {csv_path}")

        notes = load_chart(csv_path)
        errors = validate_chart(notes, filename)

        if errors:
            raise ValueError("\n".join(errors))

        for lane in range(NUM_LANES):
            lane_notes = [
                time_ms
                for time_ms, note_lane in notes
                if note_lane == lane
            ]

            chart_base[slot][lane] = len(lane_memory[lane])
            chart_count[slot][lane] = len(lane_notes)
            lane_memory[lane].extend(lane_notes)

    for lane, notes in enumerate(lane_memory):
        if len(notes) > MAX_NOTES_PER_LANE:
            raise ValueError(
                f"Lane {lane} has {len(notes)} notes for the whole song; "
                f"the limit is {MAX_NOTES_PER_LANE}."
            )

    return lane_memory, chart_base, chart_count


def generate_lane_data(lane, notes):
    values = notes if notes else [0]
    rows = [
        ", ".join(map(str, values[start:start + 16]))
        for start in range(0, len(values), 16)
    ]

    lines = [
        f"    localparam int N{lane}_N = {len(notes)};",
        f"    localparam int N{lane}_SIZE = {len(values)};",
        f"    localparam int N{lane}_T [N{lane}_SIZE] = '{{",
        "        " + ",\n        ".join(rows),
        "    };",
        ""
    ]

    return lines


def generate_lookup_function(function_name, values):
    lines = [
        f"    function automatic int {function_name}"
        "(input int d, input int lane);",
        "        case (d)"
    ]

    for slot in range(NUM_SLOTS):
        entries = " ".join(
            f"{lane}: return {values[slot][lane]};"
            for lane in range(NUM_LANES)
        )

        lines.extend([
            f"            {slot}: begin",
            f"                case (lane) {entries} "
            "default: return 0; endcase",
            "            end"
        ])

    lines.extend([
        "            default: return 0;",
        "        endcase",
        "    endfunction",
        ""
    ])

    return lines


def generate_systemverilog(song_name, lane_memory, chart_base, chart_count):
    ident = package_identifier(song_name)

    lines = [
        f"// Charts of the song {song_name!r}, generated by "
        "chart_compiler.py. Do not edit by hand.",
        "// Time 0 = start of the audio file. Chart d: 0 Easy, 1 Normal, "
        "2 Hard.",
        "// One list per lane, the three charts back to back. song_base() and",
        "// song_count() give the start and the length of a chart inside the "
        "list",
        "// of that lane, song_time() reads one entry and song_len() gives "
        "the",
        "// length of the whole list.",
        "// To play it, chart_data_pkg appends this list to its own lane "
        "data and",
        "// maps the song's three slots to song_base() / song_count().",
        f"package chart_{ident}_pkg;",
        ""
    ]

    for lane, notes in enumerate(lane_memory):
        lines.extend(generate_lane_data(lane, notes))

    lines.extend([
        "    function automatic logic [19:0] song_time"
        "(input int lane, input int a);",
        "        case (lane)"
    ])

    for lane in range(NUM_LANES):
        lines.append(
            f"            {lane}: begin if (a >= 0 && a < N{lane}_N) "
            f"return 20'(N{lane}_T[a]); end"
        )

    lines.extend([
        "            default: ;",
        "        endcase",
        "        return 20'd0;",
        "    endfunction",
        "",
        "    function automatic int song_len(input int lane);",
        "        case (lane)"
    ])

    for lane in range(NUM_LANES):
        lines.append(f"            {lane}: return N{lane}_N;")

    lines.extend([
        "            default: return 0;",
        "        endcase",
        "    endfunction",
        ""
    ])

    lines.extend(generate_lookup_function("song_base", chart_base))
    lines.extend(generate_lookup_function("song_count", chart_count))

    lines.append("endpackage")

    return "\n".join(lines) + "\n"


def compile_song(song_name):
    lane_memory, chart_base, chart_count = compile_charts(song_name)

    sv_code = generate_systemverilog(
        song_name,
        lane_memory,
        chart_base,
        chart_count
    )

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    output_file = OUTPUT_DIR / f"chart_{package_identifier(song_name)}_pkg.sv"
    temp_file = OUTPUT_DIR / "chart_package.tmp"

    try:
        temp_file.write_text(sv_code, encoding="utf-8")
        temp_file.replace(output_file)
    finally:
        if temp_file.exists():
            temp_file.unlink()

    print("\nChart compilation successful!")
    print(f"Song: {song_name}")

    for lane, notes in enumerate(lane_memory):
        print(f"Lane {lane}: {len(notes)} notes")

    print("\nChart slots:")

    for slot, difficulty in enumerate(DIFFICULTIES):
        total = sum(chart_count[slot])
        print(f"Slot {slot}: {difficulty.upper()} - {total} notes")

    print(f"\nSystemVerilog generated: {output_file}")

    return output_file


def main():
    parser = argparse.ArgumentParser(
        description="Compile one song's charts into a SystemVerilog package."
    )

    parser.add_argument(
        "song",
        help="Song name, without difficulty or file extension."
    )

    args = parser.parse_args()
    song_name = args.song.strip()

    if not song_name or Path(song_name).name != song_name:
        parser.error("Enter only the song name, without a folder path.")

    try:
        compile_song(song_name)
    except (ValueError, FileNotFoundError, OSError, csv.Error) as error:
        print("\nChart compilation failed!")
        print(f"Reason: {error}")
        print("No new chart package was generated.")
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
