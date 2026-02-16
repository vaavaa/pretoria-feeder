#!/bin/bash
# Скачать готовый YOLOv9-s ONNX (640) с Hugging Face вместо сборки.
# Если build-yolov9-s-640.sh падает — используй этот скрипт и положи модель в models/.

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
MODELS_DIR="$PROJECT_DIR/models"
OUTPUT_FILE="yolov9-s-640.onnx"
# Kalray/yolov9: yolov9s.onnx, COCO 80 классов, подходит для Frigate
URL="https://huggingface.co/Kalray/yolov9/resolve/main/yolov9s.onnx"

echo "Download YOLOv9-s ONNX (alternative to build)"
echo "URL: $URL"
echo "Output: $MODELS_DIR/$OUTPUT_FILE"
mkdir -p "$MODELS_DIR"

# Сначала качаем во временный файл (права в /tmp обычно есть), потом переносим
TMP_FILE="/tmp/yolov9-s-640.onnx.$$"
curl -L -o "$TMP_FILE" "$URL"

if ! mv "$TMP_FILE" "$MODELS_DIR/$OUTPUT_FILE"; then
  echo "Ошибка: нет прав на запись в $MODELS_DIR (папка могла быть создана от root)."
  echo "Выполни: sudo chown -R \$(whoami) $MODELS_DIR"
  rm -f "$TMP_FILE"
  exit 1
fi

echo "Done: $MODELS_DIR/$OUTPUT_FILE"
ls -la "$MODELS_DIR/$OUTPUT_FILE"
