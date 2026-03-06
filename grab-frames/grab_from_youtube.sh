#!/usr/bin/env bash
# Захват кадров из YouTube (в т.ч. live). Разрешение — максимальное (best).
# Требуется: yt-dlp, ffmpeg. Каталог dataset/ создаётся при необходимости.
#
# Использование:
#   ./grab_from_youtube.sh [URL] [каталог_кадров]
#   ./grab_from_youtube.sh "https://..." dataset
#
# Режим "сначала в файл" (надёжнее при обрывах): задайте переменную SAVE_FIRST=1
#   SAVE_FIRST=1 ./grab_from_youtube.sh "https://..."
# Режим "5 циклов, пауза 3 мин" (разнообразие для разметки кормушки):
#   GRAB_CYCLES=5 GRAB_INTERVAL=180 ./grab_from_youtube.sh "https://..." dataset
#   Опционально: GRAB_DURATION=60 — секунд съёмки за цикл (по умол. 60; кадр раз в 2 с → ~30 кадров за цикл).
# При ошибке "Precondition check failed" / 400: обновите yt-dlp (pip install -U yt-dlp)
#   или попробуйте: YT_PLAYER_CLIENT=web ./grab_from_youtube.sh "https://..."

set -e
URL="${1:-https://www.youtube.com/watch?v=BVbFRP_vIIc}"
OUT_DIR="${2:-dataset}"
mkdir -p "$OUT_DIR"

# Режим циклов: N циклов съёмки, между циклами пауза (для разнообразия сцен у кормушки)
GRAB_CYCLES="${GRAB_CYCLES:-0}"       # 0 = один непрерывный запуск
GRAB_INTERVAL="${GRAB_INTERVAL:-180}" # секунд между циклами (по умол. 3 мин)
GRAB_DURATION="${GRAB_DURATION:-60}"  # секунд съёмки за один цикл (при кадре раз в 2 с → ~30 кадров)

# Максимальное качество. -f b = best pre-merged (без предупреждения).
# --hls-prefer-native: качать HLS сегменты самим yt-dlp (с нужными заголовками), иначе ffmpeg получит URL и даст 403.
FORMAT="b"
YT_OPTS=(-f "$FORMAT" --no-part --hls-prefer-native)
# Обход "Precondition check failed" / 400: другой клиент API (если не поможет — обновите: pip install -U yt-dlp)
[[ -n "${YT_PLAYER_CLIENT}" ]] && YT_OPTS+=(--extractor-args "youtube:player_client=${YT_PLAYER_CLIENT}")

echo "URL: $URL"
echo "Кадры: $OUT_DIR/%06d.jpg (1 кадр каждые 2 с, JPEG q:v 2)"
if [[ -n "${GRAB_CYCLES}" && "${GRAB_CYCLES}" -gt 0 ]]; then
  echo "Режим: ${GRAB_CYCLES} циклов, пауза ${GRAB_INTERVAL} с между циклами, ${GRAB_DURATION} с съёмки за цикл."
fi
echo "Остановка: Ctrl+C"
echo ""

if [[ -n "${SAVE_FIRST}" ]]; then
  # Режим: сначала сохраняем поток в файл, потом режем кадры.
  # При обрыве стрима уже скачанное остаётся, кадры из него извлекутся.
  TMP_VIDEO="${OUT_DIR}/_stream_$$.mkv"
  trap "rm -f '$TMP_VIDEO'" EXIT
  echo "Режим: сначала в файл, затем извлечение кадров."
  yt-dlp "${YT_OPTS[@]}" -o "$TMP_VIDEO" "$URL" || true
  if [[ -s "$TMP_VIDEO" ]]; then
    NEXT=$((1 + $(ls -1 "$OUT_DIR"/[0-9]*.jpg 2>/dev/null | wc -l)))
    ffmpeg -hide_banner -loglevel warning -i "$TMP_VIDEO" \
      -vf fps=0.5 -q:v 2 -start_number "$NEXT" -y "$OUT_DIR/%06d.jpg"
  fi
  exit 0
fi

# Функция одного сеанса съёмки: в pipe или с таймаутом, с продолжением нумерации.
run_capture() {
  local start_num
  start_num=$(($(ls -1 "$OUT_DIR"/[0-9]*.jpg 2>/dev/null | wc -l) + 1))
  if [[ -n "${GRAB_CYCLES}" && "${GRAB_CYCLES}" -gt 0 ]]; then
    timeout "${GRAB_DURATION}" yt-dlp "${YT_OPTS[@]}" -o - "$URL" | \
      ffmpeg -hide_banner -loglevel warning -i pipe:0 \
        -vf fps=0.5 -q:v 2 -start_number "$start_num" -y "$OUT_DIR/%06d.jpg" || true
  else
    yt-dlp "${YT_OPTS[@]}" -o - "$URL" | \
      ffmpeg -hide_banner -loglevel warning -i pipe:0 \
        -vf fps=0.5 -q:v 2 -start_number "$start_num" -y "$OUT_DIR/%06d.jpg"
  fi
}

if [[ -n "${GRAB_CYCLES}" && "${GRAB_CYCLES}" -gt 0 ]]; then
  for ((cycle=1; cycle<=GRAB_CYCLES; cycle++)); do
    echo "=== Цикл $cycle / $GRAB_CYCLES (съёмка ${GRAB_DURATION} с) ==="
    run_capture
    if [[ $cycle -lt $GRAB_CYCLES ]]; then
      echo "Пауза ${GRAB_INTERVAL} с до следующего цикла..."
      sleep "$GRAB_INTERVAL"
    fi
  done
  echo "Готово. Кадров в $OUT_DIR: $(ls -1 "$OUT_DIR"/[0-9]*.jpg 2>/dev/null | wc -l)"
else
  # Прямой поток в ffmpeg. --hls-prefer-native: yt-dlp сам качает сегменты и пишет в pipe (без 403).
  run_capture
fi
