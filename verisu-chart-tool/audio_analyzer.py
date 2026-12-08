from pathlib import Path
import argparse
import csv

import librosa
import numpy as np


SAMPLE_RATE = 22050
HOP_LENGTH = 256
TIGHTNESS = 200
MIN_NOTE_TIME_MS = 2000


def analyze_audio(audio_path):
    print(f"Loading audio: {audio_path}")

    audio, sample_rate = librosa.load(
        audio_path,
        sr=SAMPLE_RATE,
        mono=True
    )

    print(f"Audio duration: {librosa.get_duration(y=audio, sr=sample_rate):.2f} seconds")
    print("Analyzing beats...")

    onset_envelope = librosa.onset.onset_strength(
        y=audio,
        sr=sample_rate,
        hop_length=HOP_LENGTH
    )

    tempo, beat_frames = librosa.beat.beat_track(
        onset_envelope=onset_envelope,
        sr=sample_rate,
        hop_length=HOP_LENGTH,
        tightness=TIGHTNESS,
        trim=True
    )

    beat_times = librosa.frames_to_time(
        beat_frames,
        sr=sample_rate,
        hop_length=HOP_LENGTH
    )

    tempo = float(np.asarray(tempo).reshape(-1)[0])

    print(f"Estimated BPM: {tempo:.2f}")
    print(f"Detected beats: {len(beat_times)}")

    return beat_times


def export_beats(beat_times, output_path):
    output_path = Path(output_path)
    output_path.parent.mkdir(parents=True, exist_ok=True)

    exported = [
        round(float(time) * 1000)
        for time in beat_times
        if round(float(time) * 1000) >= MIN_NOTE_TIME_MS
    ]

    with output_path.open("w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)
        writer.writerow(["time_ms"])
        writer.writerows([[time] for time in exported])

    print(f"\nExported beats: {len(exported)}")

    if exported:
        intervals = np.diff(exported)

        print(f"First beat: {exported[0]} ms")
        print(f"Last beat: {exported[-1]} ms")

        if len(intervals):
            print(f"Average interval: {np.mean(intervals) / 1000:.4f} seconds")
            print(f"Median interval: {np.median(intervals) / 1000:.4f} seconds")

    print(f"Saved to: {output_path}")


def main():
    parser = argparse.ArgumentParser(
        description="Analyze audio and export detected beat timestamps."
    )

    parser.add_argument(
        "audio",
        help="Path to an MP3 or WAV audio file."
    )

    parser.add_argument(
        "-o",
        "--output",
        help="Optional output CSV path."
    )

    args = parser.parse_args()
    audio_path = Path(args.audio)

    if not audio_path.is_file():
        parser.error(f"Audio file not found: {audio_path}")

    output_path = (
        Path(args.output)
        if args.output
        else Path("charts") / f"{audio_path.stem}_beats.csv"
    )

    beat_times = analyze_audio(audio_path)
    export_beats(beat_times, output_path)

    print("\nAnalysis completed.")


if __name__ == "__main__":
    main()
