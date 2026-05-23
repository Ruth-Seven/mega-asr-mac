# Mega-ASR Mac

Native macOS app wrapper for the Mega-ASR workspace.

## What works now

- Realtime microphone transcription through Apple's local Speech framework.
- A persistent recording and transcript list stored in Application Support.
- Saved `.caf` audio files for new recordings.
- Folder and tag organization for recordings.
- Sidebar filters for folders and tags.
- Audio playback and "Show in Finder" from the selected recording.
- OpenAI-compatible model summaries, including a DeepSeek preset.
- Side-by-side Transcript and Summary Markdown editing.
- Create, edit, delete, and export transcript documents as Markdown.
- A simple input level meter and live partial transcript preview.

## Why the app uses Speech.framework first

The upstream Mega-ASR repository currently exposes file-based inference through
`infer.py` and `MegaASR.model.megaASR.MegaASR`. It does not ship a realtime
streaming API. This macOS app is structured so the UI and document workflow are
already native and realtime; the recognizer backend can later be swapped to a
chunked Mega-ASR bridge that writes short audio windows and calls the Python
model.

## Build

```bash
./macapp/Scripts/build_app.sh
```

The built app is written to:

```text
macapp/build/Mega-ASR Mac.app
```

## Run

Open the app from Finder or run:

```bash
open "macapp/build/Mega-ASR Mac.app"
```

macOS will ask for microphone and speech recognition permissions on first use.

## Summaries

Open `Model`, choose the DeepSeek preset or a custom OpenAI-compatible endpoint,
enter an API key, then click `Summarize`. The generated Markdown summary is saved
next to the transcript and included when exporting the recording as Markdown.
