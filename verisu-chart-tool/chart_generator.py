from pathlib import Path
import argparse
import csv
import random


MIN_NOTE_TIME_MS = 2000
MIN_NOTE_SPACING_MS = 150
MIN_BEAT_INTERVAL_MS = 300
MAX_BEAT_INTERVAL_MS = 650
MAX_NOTES_PER_LANE = 1023
NUM_LANES = 4

DIFFICULTIES = {
    "easy": {
        "half_beat_probability": 0.00,
        "chord_probability": 0.00
    },
    "normal": {
        "half_beat_probability": 0.45,
        "chord_probability": 0.08
    },
    "hard": {
        "half_beat_probability": 1.00,
        "chord_probability": 0.00
    }
}


def load_beats(input_path):
    beats = []

    with input_path.open("r", newline="", encoding="utf-8") as file:
        reader = csv.DictReader(file)

        if reader.fieldnames != ["time_ms"]:
            raise ValueError("CSV must contain exactly one column: time_ms")

        for line_number, row in enumerate(reader, start=2):
            try:
                time_ms = int(row["time_ms"])
            except (ValueError, TypeError):
                raise ValueError(f"Invalid timestamp on line {line_number}.")

            if time_ms < MIN_NOTE_TIME_MS:
                raise ValueError(
                    f"Timestamp on line {line_number} is earlier than "
                    f"{MIN_NOTE_TIME_MS} ms."
                )

            beats.append(time_ms)

    if not beats:
        raise ValueError("The beats CSV contains no timestamps.")

    return sorted(set(beats))


def generate_events(beats, half_beat_probability, rng):
    events = list(beats)
    added = 0

    for current, following in zip(beats, beats[1:]):
        interval = following - current

        if MIN_BEAT_INTERVAL_MS <= interval <= MAX_BEAT_INTERVAL_MS:
            if rng.random() < half_beat_probability:
                midpoint = (current + following) // 2
                events.append(midpoint)
                added += 1

    return sorted(set(events)), added


def assign_lanes(events, rng):
    lane_counts = [0] * NUM_LANES
    last_lane_time = [-MIN_NOTE_SPACING_MS] * NUM_LANES

    notes = []
    previous_lane = None

    for time_ms in events:
        eligible = [
            lane
            for lane in range(NUM_LANES)
            if lane_counts[lane] < MAX_NOTES_PER_LANE
            and time_ms - last_lane_time[lane] >= MIN_NOTE_SPACING_MS
        ]

        if not eligible:
            continue

        least_used = min(lane_counts[lane] for lane in eligible)

        candidates = [
            lane for lane in eligible
            if lane_counts[lane] == least_used
        ]

        if previous_lane in candidates and len(candidates) > 1:
            candidates.remove(previous_lane)

        lane = rng.choice(candidates)

        notes.append({
            "time_ms": time_ms,
            "lane": lane
        })

        lane_counts[lane] += 1
        last_lane_time[lane] = time_ms
        previous_lane = lane

    return notes


def add_chords(notes, chord_probability, rng):
    lane_counts = [0] * NUM_LANES
    lane_times = [[] for _ in range(NUM_LANES)]

    for note in notes:
        lane = note["lane"]
        lane_counts[lane] += 1
        lane_times[lane].append(note["time_ms"])

    additional = []

    for note in notes:
        if rng.random() >= chord_probability:
            continue

        time_ms = note["time_ms"]
        original_lane = note["lane"]

        eligible = [
            lane
            for lane in range(NUM_LANES)
            if lane != original_lane
            and lane_counts[lane] < MAX_NOTES_PER_LANE
            and all(
                abs(time_ms - existing_time) >= MIN_NOTE_SPACING_MS
                for existing_time in lane_times[lane]
            )
        ]

        if not eligible:
            continue

        lane = rng.choice(eligible)

        additional.append({
            "time_ms": time_ms,
            "lane": lane
        })

        lane_counts[lane] += 1
        lane_times[lane].append(time_ms)

    combined = sorted(
        notes + additional,
        key=lambda note: (note["time_ms"], note["lane"])
    )

    return combined, len(additional)


def save_chart(notes, output_path):
    output_path.parent.mkdir(parents=True, exist_ok=True)

    with output_path.open("w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)
        writer.writerow(["time_ms", "lane"])

        writer.writerows(
            (note["time_ms"], note["lane"])
            for note in notes
        )

    print(f"Saved: {output_path}")


def generate_charts(input_path, output_dir="charts", seed=42):
    input_path = Path(input_path)
    output_dir = Path(output_dir)

    if not input_path.is_file():
        raise FileNotFoundError(f"Cannot find beats CSV: {input_path}")

    song_name = input_path.stem.removesuffix("_beats")
    rng = random.Random(seed)
    beats = load_beats(input_path)

    print(f"Song: {song_name}")
    print(f"Loaded {len(beats)} beat timestamps.")

    for difficulty, settings in DIFFICULTIES.items():
        print(f"\n=== GENERATING {difficulty.upper()} ===")

        events, added = generate_events(
            beats,
            settings["half_beat_probability"],
            rng
        )

        print(f"Main beats: {len(beats)}")
        print(f"Added half-beat events: {added}")
        print(f"Total events: {len(events)}")

        notes = assign_lanes(events, rng)
        print(f"Notes before chords: {len(notes)}")

        notes, chord_count = add_chords(
            notes,
            settings["chord_probability"],
            rng
        )

        print(f"Additional chord notes: {chord_count}")
        print(f"Total notes: {len(notes)}")

        lane_counts = [0] * NUM_LANES

        for note in notes:
            lane_counts[note["lane"]] += 1

        for lane, count in enumerate(lane_counts):
            print(f"Lane {lane}: {count}")

        output_path = output_dir / f"{song_name}_{difficulty}.csv"
        save_chart(notes, output_path)

    print("\nAll charts generated successfully.")


def main():
    parser = argparse.ArgumentParser(
        description="Generate Easy, Normal, and Hard rhythm-game charts."
    )

    parser.add_argument(
        "beats_csv",
        help="Path to the beats CSV file."
    )

    parser.add_argument(
        "-o",
        "--output-dir",
        default="charts",
        help="Folder for generated charts."
    )

    args = parser.parse_args()

    try:
        generate_charts(args.beats_csv, args.output_dir)
    except (FileNotFoundError, ValueError, OSError) as error:
        print(f"ERROR: {error}")
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
