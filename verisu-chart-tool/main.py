from pathlib import Path
import argparse
import subprocess
import sys

from chart_compiler import package_identifier


PROJECT_DIR = Path(__file__).resolve().parent

AUDIO_ANALYZER = PROJECT_DIR / "audio_analyzer.py"
CHART_GENERATOR = PROJECT_DIR / "chart_generator.py"
CHART_VALIDATOR = PROJECT_DIR / "chart_validator.py"
CHART_COMPILER = PROJECT_DIR / "chart_compiler.py"

CHART_DIR = PROJECT_DIR / "charts"
OUTPUT_DIR = PROJECT_DIR / "output"


def run_step(step_name, script_path, arguments):
    print(f"\n{'=' * 55}")
    print(step_name)
    print("=" * 55)

    if not script_path.is_file():
        print(f"ERROR: Script not found: {script_path}")
        return False

    command = [
        sys.executable,
        str(script_path),
        *[str(argument) for argument in arguments]
    ]

    try:
        result = subprocess.run(command, cwd=PROJECT_DIR)

    except OSError as error:
        print(f"ERROR: Could not run {step_name}: {error}")
        return False

    if result.returncode != 0:
        print(f"\nERROR: {step_name} failed. Pipeline stopped.")
        return False

    print(f"\n{step_name} completed successfully.")
    return True


def main():
    parser = argparse.ArgumentParser(
        description="Generate rhythm-game charts from an audio file."
    )
    parser.add_argument(
        "audio",
        help="Path to an audio file, for example audio/song.mp3"
    )

    args = parser.parse_args()

    audio_path = Path(args.audio)

    if not audio_path.is_absolute():
        audio_path = PROJECT_DIR / audio_path

    audio_path = audio_path.resolve()

    if not audio_path.is_file():
        print(f"ERROR: Audio file not found: {audio_path}")
        return 1

    song_name = audio_path.stem

    print(f"\n{'=' * 55}")
    print("PYTHON BEATMAP GENERATION PIPELINE")
    print("=" * 55)
    print(f"Song: {song_name}")
    print(f"Audio: {audio_path}")
    print(f"Python: {sys.executable}")

    CHART_DIR.mkdir(exist_ok=True)

    beats_csv = CHART_DIR / f"{song_name}_beats.csv"

    steps = [
        (
            "STEP 1/4 - AUDIO ANALYSIS",
            AUDIO_ANALYZER,
            [audio_path]
        ),
        (
            "STEP 2/4 - CHART GENERATION",
            CHART_GENERATOR,
            [beats_csv]
        ),
        (
            "STEP 3/4 - CHART VALIDATION",
            CHART_VALIDATOR,
            [song_name]
        ),
        (
            "STEP 4/4 - SYSTEMVERILOG COMPILATION",
            CHART_COMPILER,
            [song_name]
        )
    ]

    package_file = OUTPUT_DIR / f"chart_{package_identifier(song_name)}_pkg.sv"

    expected_files = [
        beats_csv,
        CHART_DIR / f"{song_name}_easy.csv",
        CHART_DIR / f"{song_name}_normal.csv",
        CHART_DIR / f"{song_name}_hard.csv",
        package_file
    ]

    for index, (step_name, script_path, arguments) in enumerate(steps):
        if not run_step(step_name, script_path, arguments):
            return 1

        if index == 0 and not beats_csv.is_file():
            print(f"ERROR: Beat CSV was not created: {beats_csv}")
            return 1

        if index == 1:
            for chart_file in expected_files[1:4]:
                if not chart_file.is_file():
                    print(f"ERROR: Chart was not created: {chart_file}")
                    return 1

        if index == 3 and not expected_files[4].is_file():
            print(f"ERROR: Package was not created: {expected_files[4]}")
            return 1

    print(f"\n{'=' * 55}")
    print("PIPELINE COMPLETED SUCCESSFULLY!")
    print("=" * 55)
    print(f"Song: {song_name}")
    print("\nGenerated files:")

    for file_path in expected_files:
        print(f"  {file_path.relative_to(PROJECT_DIR)}")

    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except KeyboardInterrupt:
        print("\nPipeline cancelled by user.")
        raise SystemExit(130)
