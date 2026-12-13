# App Store screenshots — 6.9" (1320×2868)

Six annotated shots composed by `scripts/compose-store-screenshots.py` from
CI captures: title, numbered callout, leader line and footer caption.

App Store Connect publishes these through the `APP_IPHONE_67` display type,
which accepts 1320×2868 (6.9") alongside 1290×2796 (6.7").

Upload after the current review finishes, because ASC rejects screenshot
changes while a version is `WAITING_FOR_REVIEW`:

```
python3 scripts/upload_screenshots.py \
  --dir docs/app-store/shots-6.9 --version 1.0 --delete-old
```

`--delete-old` removes the older `APP_IPHONE_61` set, whose images are
1206×2622 captures without captions.
