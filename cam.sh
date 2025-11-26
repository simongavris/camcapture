#!/usr/bin/env bash

set -e

# -------------------------------
# CLI ARGUMENTS
# -------------------------------
OUTPUT=""
VERBOSE="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -o|--output)
      OUTPUT="$2"
      shift 2
      ;;
    -v|--verbose)
      VERBOSE="true"
      shift 1
      ;;
    *)
      echo "Unknown option: $1"
      echo "Usage: camcap.sh -o OUTPUT_DIR [-v]"
      exit 1
      ;;
  esac
done

if [[ -z "$OUTPUT" ]]; then
  echo "Usage: camcap.sh -o OUTPUT_DIR [-v]"
  exit 1
fi

mkdir -p "$OUTPUT"

# -------------------------------
# LIST VIDEO DEVICES
# -------------------------------
echo "Listing video cameras..."
DEVICES=$(ffmpeg -f avfoundation -list_devices true -i "" 2>&1 | awk '
  /AVFoundation video devices:/ {in_video=1; next}
  /AVFoundation audio devices:/ {in_video=0}
  in_video && /\[[0-9]+\]/ {print}
')

echo "$DEVICES"

read -p "Choose camera index (the number in [ ] above]: " CAM
echo
echo "Using camera index: $CAM"
echo

# -------------------------------
# START PREVIEW (ffplay)
# -------------------------------
echo "Starting preview window..."

if [[ "$VERBOSE" == "true" ]]; then
  ffplay \
    -f avfoundation \
    -pixel_format nv12 \
    -framerate 30 \
    -i "$CAM" &
else
  ffplay -loglevel error \
    -f avfoundation \
    -pixel_format nv12 \
    -framerate 30 \
    -i "$CAM" \
    >/dev/null 2>&1 &
fi

PREVIEW_PID=$!
sleep 1

echo "Preview running. Close the window or use 'q' here to quit."
echo "Press Enter to capture, or 'q' + Enter to quit."

# -------------------------------
# CAPTURE LOOP
# -------------------------------
while true; do
    read -r -p "> " KEY

    if [[ "$KEY" == "q" || "$KEY" == "Q" ]]; then
        echo "Quitting..."
        if kill -0 "$PREVIEW_PID" 2>/dev/null; then
          kill "$PREVIEW_PID" 2>/dev/null || true
        fi
        break
    fi

    FILENAME="$OUTPUT/frame_$(date +%Y%m%d_%H%M%S).jpg"
    echo "Capturing to $FILENAME ..."

    if [[ "$VERBOSE" == "true" ]]; then
        if ! ffmpeg \
          -y \
          -f avfoundation \
          -pixel_format nv12 \
          -framerate 30 \
          -i "$CAM" \
          -frames:v 1 "$FILENAME"; then
          echo "Capture failed."
          continue
        fi
    else
        if ! ffmpeg -loglevel error \
          -y \
          -f avfoundation \
          -pixel_format nv12 \
          -framerate 30 \
          -i "$CAM" \
          -frames:v 1 "$FILENAME" \
          2>/dev/null; then
          echo "Capture failed."
          continue
        fi
    fi

    if [[ -f "$FILENAME" ]]; then
        echo "Saved $FILENAME"
    else
        echo "Capture failed."
    fi
done
