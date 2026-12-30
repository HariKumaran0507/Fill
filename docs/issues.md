# Issues log

| # | Date | Issue | Attempts | State |
|---|---|---|---|---|
| 1 | 2026-12-30 | macOS CI jobs queued from 12:40 UTC while Linux jobs started at once. Cause: GitHub capacity constraints on arm64 Macs, stated in its own job notice. The open GitHub incident was first blamed without evidence. | 1: probed other labels; Intel Macs started immediately. Moved the iOS workflow to `macos-26-intel`. | Fixed |
