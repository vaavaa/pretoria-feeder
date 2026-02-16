#!/bin/bash
set -e

YOUTUBE_URL=${YOUTUBE_URL}
RTSP_URL=${RTSP_URL:-rtsp://mediamtx:8554/youtube}
VIDEO_ENCODER=${VIDEO_ENCODER:-auto} # auto|nvenc|x264

if [ -z "$YOUTUBE_URL" ]; then
  echo "YOUTUBE_URL is not set"
  exit 1
fi

echo "Starting YouTube → RTSP proxy"
echo "Source: $YOUTUBE_URL"
echo "Output: $RTSP_URL"

while true; do
  # Выбор кодера:
  # - nvenc: максимально разгружает CPU, использует GPU
  # - x264: fallback если GPU недоступен
  if [ "$VIDEO_ENCODER" = "nvenc" ]; then
    USE_NVENC=1
  elif [ "$VIDEO_ENCODER" = "x264" ]; then
    USE_NVENC=0
  else
    if ffmpeg -hide_banner -encoders 2>/dev/null | grep -qE '^\s*V\.\.\.\.\s+h264_nvenc\s'; then
      USE_NVENC=1
    else
      USE_NVENC=0
    fi
  fi

  if [ "$USE_NVENC" = "1" ]; then
    echo "Encoder: h264_nvenc (GPU)"
    VCODEC_ARGS="-c:v h264_nvenc -preset p4 -tune ll -rc cbr -b:v 2000k -maxrate 2500k -bufsize 1000k -profile:v main"
  else
    echo "Encoder: libx264 (CPU)"
    # Минимизация CPU: ultrafast + ограничение потоков + CBR-подобный режим
    VCODEC_ARGS="-c:v libx264 -preset ultrafast -tune zerolatency -threads 2 -b:v 2000k -maxrate 2500k -bufsize 1000k -profile:v baseline -level 3.0"
  fi

  streamlink --stdout "$YOUTUBE_URL" best | \
  ffmpeg -re -i pipe:0 \
  -vf scale=1024:576,fps=20 \
  $VCODEC_ARGS \
  -pix_fmt yuv420p \
  -g 20 -keyint_min 20 -sc_threshold 0 \
  -bf 0 -flags low_delay \
  -c:a aac -b:a 128k \
  -f rtsp -rtsp_transport tcp \
  "$RTSP_URL"

  echo "Stream ended or crashed. Restarting in 5 sec..."
  sleep 5
done
