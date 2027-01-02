# Verification

App code at 83004c0, tested again at bc22e45 (only tests and docs changed), [CI run](https://github.com/HariKumaran0507/Fill/actions/runs/53185572989), 2027-01-01. Its artifacts hold the test results and screenshots and expire.
Based on an independent check of 98f1fb8, updated for the fixes and tests added since. IDs are from section 8 of [design.md](design.md).

**42 verified** by a test that asserts the behaviour, a screenshot, or the user's iPhone: SET-1, SET-2, TOD-1, TOD-2, TOD-3, TOD-4, TOD-5, TOD-6, TOD-8, TOD-9, TOD-10, TOD-11, TOD-12, TOD-14, TOD-15, PRO-3, PRO-5, PRO-6, PRO-7, PRO-8, PRO-9, PRO-10, PRO-11, PRO-12, NOT-4, NOT-5, NOT-6, QCK-6, QCK-7, LIV-5, WEK-1, WEK-2, WEK-3, WEK-4, APP-2, APP-4, APP-6, FLO-1, FLO-5, FLO-6, FLO-7, FLO-8.

**33 partly verified.** What is still unproven:

| ID | Unproven |
|---|---|
| SET-3 | Permission prompt itself: allow and decline |
| SET-4 | Quitting setup midway |
| TOD-7 | Wrapping above 6 slots at normal text size |
| TOD-13 | Source labels other than App |
| TOD-16 | Opening Settings from the link |
| TOD-17 | Day change while open |
| PRO-1 | Age and time pickers |
| PRO-2 | Tapping the supplement switches |
| PRO-4 | Dragging the slider |
| NOT-1 | Exact delivery times |
| NOT-2 | The real notification button |
| NOT-3 | The real notification button |
| NOT-7 | Behaviour in a Focus |
| NOT-8 | The sounds and silent-mode vibration |
| NOT-9 | A real tap on a nudge |
| QCK-1 | The +1 button. The Home Screen widget shows the right count on the user's iPhone (2027-01-02) |
| QCK-3 | Real widget refresh |
| QCK-4 | The error states on a real iPhone. Its widget does read the data |
| QCK-5 | Action Button and Back Tap |
| LIV-1 | +½ and the Dynamic Island |
| LIV-2 | Countdown look; Undo leaving after 6 s |
| LIV-3 | Restart after 4 h |
| LIV-4 | Ending at the goal or cutoff |
| HLT-1 | The real permission prompt |
| HLT-2 | Real Apple Health data |
| APP-1 | Airplane mode |
| APP-3 | The alert on screen |
| APP-5 | VoiceOver and Reduce Motion in use |
| APP-7 | Widget placeholder |
| FLO-2 | Morning nudge delivery |
| FLO-3 | The real sequence |
| FLO-4 | Logging from a real banner |
| FLO-9 | Widget and NFC |

**2 not verified:**

| ID | Reason |
|---|---|
| QCK-2 | Needs an iPhone |
| HAP-1 | Needs an iPhone. Uses the system success haptic, not the custom pattern in the spec |
