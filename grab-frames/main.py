import cv2, os, time
import numpy as np

RTSP = "rtsp://mediamtx:8554/youtube"
OUT_FULL = "dataset/full"
OUT_ROI = "dataset/roi"
os.makedirs(OUT_FULL, exist_ok=True)
os.makedirs(OUT_ROI, exist_ok=True)

# ROI под кормушку: x,y,w,h (ПОДОБРАТЬ)
x,y,w,h = 260,80,1200,740

min_interval = 0.5      # не чаще чем раз в 0.5 сек
motion_thresh = 18      # порог чувствительности
min_changed = 2500      # сколько пикселей должно "поменяться"

cap = cv2.VideoCapture(RTSP)
assert cap.isOpened(), "RTSP not opened"

prev = None
last_save = 0
idx = 0

while True:
    ok, frame = cap.read()
    if not ok:
        time.sleep(0.2)
        continue

    roi = frame[y:y+h, x:x+w]
    gray = cv2.cvtColor(roi, cv2.COLOR_BGR2GRAY)
    gray = cv2.GaussianBlur(gray, (5,5), 0)

    if prev is None:
        prev = gray
        continue

    diff = cv2.absdiff(prev, gray)
    _, th = cv2.threshold(diff, motion_thresh, 255, cv2.THRESH_BINARY)
    changed = int(np.sum(th > 0))

    now = time.time()
    if changed > min_changed and (now - last_save) >= min_interval:
        idx += 1
        last_save = now
        full_path = f"{OUT_FULL}/{idx:06d}.jpg"
        roi_path  = f"{OUT_ROI}/{idx:06d}.jpg"
        cv2.imwrite(full_path, frame, [int(cv2.IMWRITE_JPEG_QUALITY), 92])
        cv2.imwrite(roi_path, roi,   [int(cv2.IMWRITE_JPEG_QUALITY), 92])
        print(f"saved {idx:06d} changed={changed}")

    prev = gray  