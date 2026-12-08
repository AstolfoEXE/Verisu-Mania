
from pathlib import Path
import csv
import sys

import pygame


# ==========================================
# PROJECT CONFIGURATION
# ==========================================

PROJECT_DIR = Path(__file__).resolve().parent

AUDIO_DIR = PROJECT_DIR / "audio"
CHART_DIR = PROJECT_DIR / "charts"

WINDOW_WIDTH = 900
WINDOW_HEIGHT = 700
FPS = 60

LANE_COUNT = 4
LANE_KEYS = ["D", "F", "J", "K"]

APPROACH_TIME_MS = 1200

TOP_Y = 100
HIT_LINE_Y = 590

LANE_WIDTH = 150
NOTE_WIDTH = 110
NOTE_HEIGHT = 22

BACKGROUND = (18, 20, 30)
LANE_BACKGROUND = (30, 33, 46)
LANE_BORDER = (75, 80, 100)
HIT_LINE_COLOR = (255, 255, 255)
TEXT_COLOR = (235, 235, 245)

LANE_COLORS = [
    (70, 160, 255),
    (80, 220, 160),
    (255, 190, 65),
    (220, 100, 255),
]


# ==========================================
# SONG SELECTION
# ==========================================

def get_song_name():
    if len(sys.argv) >= 2:
        song_name = sys.argv[1].strip()
    else:
        song_name = "christmasai"

    # Only accept a filename stem, not a folder path.
    if not song_name or Path(song_name).name != song_name:
        raise ValueError("Enter a song filename without folders.")

    return song_name


# ==========================================
# LOAD CHART
# ==========================================

def load_chart(file_path):
    if not file_path.exists():
        raise FileNotFoundError(f"Chart not found: {file_path}")

    notes = []

    with file_path.open(
        "r",
        newline="",
        encoding="utf-8"
    ) as file:

        reader = csv.DictReader(file)

        if reader.fieldnames != ["time_ms", "lane"]:
            raise ValueError(
                "Chart must contain time_ms,lane columns."
            )

        for row in reader:
            time_ms = int(row["time_ms"])
            lane = int(row["lane"])

            if not 0 <= lane < LANE_COUNT:
                raise ValueError(f"Invalid lane: {lane}")

            notes.append({
                "time_ms": time_ms,
                "lane": lane
            })

    notes.sort(
        key=lambda note: (
            note["time_ms"],
            note["lane"]
        )
    )

    return notes


# ==========================================
# DRAWING FUNCTIONS
# ==========================================

def draw_text(surface, font, text, x, y, color=TEXT_COLOR):
    image = font.render(str(text), True, color)
    surface.blit(image, (x, y))


def draw_lanes(surface):
    total_width = LANE_COUNT * LANE_WIDTH
    start_x = (WINDOW_WIDTH - total_width) // 2

    for lane in range(LANE_COUNT):
        x = start_x + lane * LANE_WIDTH

        pygame.draw.rect(
            surface,
            LANE_BACKGROUND,
            (x, TOP_Y, LANE_WIDTH, HIT_LINE_Y - TOP_Y)
        )

        pygame.draw.rect(
            surface,
            LANE_BORDER,
            (x, TOP_Y, LANE_WIDTH, HIT_LINE_Y - TOP_Y),
            2
        )

        key_rect = pygame.Rect(
            x,
            HIT_LINE_Y + 15,
            LANE_WIDTH,
            55
        )

        pygame.draw.rect(
            surface,
            LANE_COLORS[lane],
            key_rect,
            border_radius=8
        )

        pygame.draw.rect(
            surface,
            (255, 255, 255),
            key_rect,
            2,
            border_radius=8
        )


def draw_hit_line(surface):
    total_width = LANE_COUNT * LANE_WIDTH
    start_x = (WINDOW_WIDTH - total_width) // 2

    pygame.draw.line(
        surface,
        HIT_LINE_COLOR,
        (start_x, HIT_LINE_Y),
        (start_x + total_width, HIT_LINE_Y),
        3
    )


def draw_notes(surface, notes, current_time_ms):
    total_width = LANE_COUNT * LANE_WIDTH
    start_x = (WINDOW_WIDTH - total_width) // 2

    for note in notes:
        note_time = note["time_ms"]
        lane = note["lane"]

        time_until_note = note_time - current_time_ms

        if time_until_note < 0:
            continue

        if time_until_note > APPROACH_TIME_MS:
            continue

        progress = 1 - time_until_note / APPROACH_TIME_MS

        y = TOP_Y + progress * (HIT_LINE_Y - TOP_Y)

        x = (
            start_x
            + lane * LANE_WIDTH
            + (LANE_WIDTH - NOTE_WIDTH) // 2
        )

        note_rect = pygame.Rect(
            x,
            int(y),
            NOTE_WIDTH,
            NOTE_HEIGHT
        )

        pygame.draw.rect(
            surface,
            LANE_COLORS[lane],
            note_rect,
            border_radius=6
        )

        pygame.draw.rect(
            surface,
            (255, 255, 255),
            note_rect,
            2,
            border_radius=6
        )


# ==========================================
# TIME DISPLAY
# ==========================================

def format_time(milliseconds):
    total_seconds = max(0, milliseconds // 1000)

    minutes = total_seconds // 60
    seconds = total_seconds % 60

    return f"{minutes:02}:{seconds:02}"


# ==========================================
# MAIN PREVIEWER
# ==========================================

def main():

    try:
        song_name = get_song_name()
    except ValueError as error:
        print(error)
        return

    audio_file = AUDIO_DIR / f"{song_name}.mp3"

    chart_files = {
        "1": ("Easy", CHART_DIR / f"{song_name}_easy.csv"),
        "2": ("Normal", CHART_DIR / f"{song_name}_normal.csv"),
        "3": ("Hard", CHART_DIR / f"{song_name}_hard.csv"),
    }

    if not audio_file.exists():
        print(f"Audio file not found: {audio_file}")
        return

    # Check that all three difficulty charts exist.
    for difficulty_name, chart_path in chart_files.values():
        if not chart_path.exists():
            print(f"{difficulty_name} chart not found: {chart_path}")
            return

    pygame.init()

    try:
        pygame.mixer.init()
        pygame.mixer.music.load(str(audio_file))
    except pygame.error as error:
        print("Could not initialize audio playback.")
        print(error)
        pygame.quit()
        return

    screen = pygame.display.set_mode(
        (WINDOW_WIDTH, WINDOW_HEIGHT)
    )

    display_song_name = song_name.replace("_", " ").upper()

    pygame.display.set_caption(
        f"{display_song_name} - Chart Previewer"
    )

    clock = pygame.time.Clock()

    title_font = pygame.font.Font(None, 42)
    font = pygame.font.Font(None, 28)
    small_font = pygame.font.Font(None, 22)

    selected_difficulty = "1"
    difficulty_name, chart_path = chart_files[selected_difficulty]

    try:
        notes = load_chart(chart_path)
        print(f"Loaded {difficulty_name}: {len(notes)} notes")
    except (OSError, ValueError) as error:
        print(error)
        pygame.quit()
        return

    current_time_ms = 0

    playing = False
    paused = False
    finished = False
    running = True

    print(f"\nSong: {display_song_name}")
    print("Chart previewer started.")
    print("Select difficulty: 1 = Easy, 2 = Normal, 3 = Hard")
    print("SPACE = Play/Pause | R = Restart | ESC = Quit")

    while running:

        clock.tick(FPS)

        # ----------------------------------
        # EVENTS
        # ----------------------------------

        for event in pygame.event.get():

            if event.type == pygame.QUIT:
                running = False

            if event.type == pygame.KEYDOWN:

                if event.key == pygame.K_ESCAPE:
                    running = False

                # Select difficulty before playback.
                if not playing and not paused:
                    if event.unicode in chart_files:

                        selected_difficulty = event.unicode

                        (
                            difficulty_name,
                            chart_path
                        ) = chart_files[selected_difficulty]

                        try:
                            notes = load_chart(chart_path)

                            print(
                                f"Loaded {difficulty_name}: "
                                f"{len(notes)} notes"
                            )

                        except (OSError, ValueError) as error:
                            print(error)
                            notes = []

                # Start or pause playback.
                if event.key == pygame.K_SPACE:

                    if not playing and not paused:

                        if not notes:
                            print("No notes loaded.")
                            continue

                        pygame.mixer.music.play()

                        playing = True
                        paused = False
                        finished = False
                        current_time_ms = 0

                    elif paused:
                        pygame.mixer.music.unpause()
                        paused = False

                    else:
                        pygame.mixer.music.pause()
                        paused = True

                # Restart the song.
                if event.key == pygame.K_r:

                    pygame.mixer.music.stop()

                    playing = False
                    paused = False
                    finished = False
                    current_time_ms = 0

        # ----------------------------------
        # UPDATE MUSIC TIME
        # ----------------------------------

        if playing and not paused:

            music_position = pygame.mixer.music.get_pos()

            if music_position >= 0:
                current_time_ms = music_position

            if not pygame.mixer.music.get_busy():

                playing = False
                paused = False
                finished = True

        # ----------------------------------
        # DRAW BACKGROUND
        # ----------------------------------

        screen.fill(BACKGROUND)

        title = title_font.render(
            f"{display_song_name} - CHART PREVIEW",
            True,
            TEXT_COLOR
        )

        screen.blit(
            title,
            (
                (WINDOW_WIDTH - title.get_width()) // 2,
                25
            )
        )

        # ----------------------------------
        # DRAW GAME AREA
        # ----------------------------------

        draw_lanes(screen)
        draw_hit_line(screen)

        if playing or paused or finished:
            draw_notes(screen, notes, current_time_ms)

        # ----------------------------------
        # DRAW INFORMATION
        # ----------------------------------

        draw_text(
            screen,
            font,
            f"Difficulty: {difficulty_name}",
            30,
            105
        )

        draw_text(
            screen,
            font,
            f"Time: {format_time(current_time_ms)}",
            30,
            140
        )

        draw_text(
            screen,
            font,
            f"Total notes: {len(notes)}",
            30,
            175
        )

        draw_text(
            screen,
            small_font,
            "D          F          J          K",
            340,
            HIT_LINE_Y + 82
        )

        # ----------------------------------
        # STATUS MESSAGE
        # ----------------------------------

        if not playing and not paused and not finished:
            message = "Select difficulty (1 / 2 / 3), then press SPACE"

        elif paused:
            message = "PAUSED - Press SPACE to continue"

        elif finished:
            message = "SONG FINISHED - Press R to restart"

        else:
            message = "PLAYING - Press SPACE to pause"

        message_image = font.render(
            message,
            True,
            TEXT_COLOR
        )

        screen.blit(
            message_image,
            (
                (WINDOW_WIDTH - message_image.get_width()) // 2,
                655
            )
        )

        pygame.display.flip()

    pygame.mixer.music.stop()
    pygame.quit()
    sys.exit()


if __name__ == "__main__":
    main()
