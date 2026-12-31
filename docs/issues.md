# Issues log

| # | Date | Issue | Attempts | State |
|---|---|---|---|---|
| 1 | 2026-12-30 | macOS CI jobs queued from 12:40 UTC while Linux jobs started at once. Cause: GitHub capacity constraints on arm64 Macs, stated in its own job notice. The open GitHub incident was first blamed without evidence. | 1: probed other labels; Intel Macs started immediately. Moved the iOS workflow to `macos-26-intel`. | Fixed |
| 2 | 2026-12-30 | First iOS run (765de0e): app compiles. Accessibility audits fail on contrast (Setup, Today, Profile) and Dynamic Type (Profile). | 1: darker secondary text and accent, dark-mode button text, segmented control replaced; audit now names elements. 64267f2: only "+ Custom oz" on Today still fails; Setup and Profile audits timed out, so not confirmed. 2: button text uses the primary colour | Testing |
| 3 | 2026-12-30 | UI test cannot reach the high-target caution in Profile. | 1: identifier moved to the combined label; test closes the keyboard first | Fixed (64267f2) |
| 4 | 2026-12-30 | On `macos-26-intel` the UI tests take 52 min (17 on arm64); two audits and the dark mode test time out. The dark mode label was correct when read after the timeout. | 1: tests back on `macos-26`; install file stays on Intel | Testing |
| 5 | 2026-12-31 | bcf72eb never compiled: no arm64 Mac was assigned within 15 min, and the Intel runner was lost during `brew install xcodegen`. | 1: pinned XcodeGen download with checksum, job time limits, rerun | Fixed (289e2af) |
| 6 | 2026-12-31 | First real iPhone install (v0.1, Sideloadly, free Apple ID): "Fill can't open your data". Likely no App Group is granted; not confirmed. | 1: fall back to the app's own folder, show an error code | Testing on device |
| 7 | 2026-12-31 | 289e2af UI tests: slot tap ignored; audits flag text fading under the tab bar, system toolbar buttons, a title containing "Button", and one unnamed contrast issue on Today. | 1: wait for scrolling to stop; audit at three scroll positions; two narrow system exemptions; title renamed; unnamed issue now prints details | Testing |
