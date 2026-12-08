from pathlib import Path
import argparse
import csv


PROJECT_DIR = Path(__file__).resolve().parent
CHART_DIR = PROJECT_DIR / "charts"

DIFFICULTIES = ("easy", "normal", "hard")

MIN_NOTE_TIME_MS = 2000
MIN_SAME_LANE_INTERVAL_MS = 150

NUM_LANES = 4
MAX_NOTES_PER_LANE = 1023


def validate_chart(file_path):
    print(f"\nChecking {file_path.name}...")

    if not file_path.is_file():
        return [f"File not found: {file_path}"], []

    errors = []
    notes = []

    try:
        with file_path.open("r", newline="", encoding="utf-8") as file:
            reader = csv.DictReader(file)

            if reader.fieldnames != ["time_ms", "lane"]:
                return [
                    "CSV must contain exactly these columns: time_ms,lane"
                ], []

            for line_number, row in enumerate(reader, start=2):
                try:
                    time_ms = int(row["time_ms"])
                    lane = int(row["lane"])
                except (ValueError, TypeError):
                    errors.append(
                        f"Line {line_number}: timestamp and lane "
                        "must be integers."
                    )
                    continue

                notes.append((time_ms, lane, line_number))

    except (OSError, csv.Error) as error:
        return [f"Could not read CSV: {error}"], []

    lane_counts = [0] * NUM_LANES
    last_lane_time = [None] * NUM_LANES
    previous_time = None

    for time_ms, lane, line_number in notes:
        if time_ms < MIN_NOTE_TIME_MS:
            errors.append(
                f"Line {line_number}: timestamp {time_ms} "
                f"is before {MIN_NOTE_TIME_MS} ms."
            )

        if previous_time is not None and time_ms < previous_time:
            errors.append(
                f"Line {line_number}: notes are not sorted by timestamp."
            )

        previous_time = time_ms

        if not 0 <= lane < NUM_LANES:
            errors.append(
                f"Line {line_number}: invalid lane {lane}."
            )
            continue

        lane_counts[lane] += 1

        previous_lane_time = last_lane_time[lane]

        if previous_lane_time is not None:
            interval = time_ms - previous_lane_time

            if interval < MIN_SAME_LANE_INTERVAL_MS:
                errors.append(
                    f"Line {line_number}: lane {lane} spacing is "
                    f"{interval} ms (minimum "
                    f"{MIN_SAME_LANE_INTERVAL_MS} ms)."
                )

        last_lane_time[lane] = time_ms

    for lane, count in enumerate(lane_counts):
        if count > MAX_NOTES_PER_LANE:
            errors.append(
                f"Lane {lane} has {count} notes; "
                f"maximum is {MAX_NOTES_PER_LANE}."
            )

    return errors, lane_counts


def validate_song(song_name):
    print(f"\n{'=' * 40}")
    print(f"VALIDATING SONG: {song_name.upper()}")
    print("=" * 40)

    all_valid = True

    for difficulty in DIFFICULTIES:
        file_path = CHART_DIR / f"{song_name}_{difficulty}.csv"
        errors, lane_counts = validate_chart(file_path)

        if errors:
            all_valid = False
            print("FAILED")

            for error in errors:
                print(f"  - {error}")

            continue

        print("PASSED")
        print(f"Total notes: {sum(lane_counts)}")

        for lane, count in enumerate(lane_counts):
            print(f"Lane {lane}: {count}")

    print("\nResult:")

    if all_valid:
        print(f"{song_name.upper()} PASSED ALL VALIDATION")
    else:
        print(f"{song_name.upper()} HAS VALIDATION ERRORS")

    return all_valid


def main():
    parser = argparse.ArgumentParser(
        description="Validate all three difficulty charts for a song."
    )

    parser.add_argument(
        "song",
        nargs="?",
        help="Song name, without the difficulty suffix or file extension."
    )

    args = parser.parse_args()
    song_name = args.song or input("Enter song name: ").strip()

    if not song_name:
        parser.error("Song name cannot be empty.")

    if Path(song_name).name != song_name or song_name in (".", ".."):
        parser.error("Enter only the song name, without a folder path.")

    return 0 if validate_song(song_name) else 1


if __name__ == "__main__":
    raise SystemExit(main())
