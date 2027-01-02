# Fill: iOS hydration tracker design

Status: **approved 2026-12-30**, with all defaults in section 12.
Sources: `ios_design_spec.pdf` (cited as §n) and `hydration_prototype.html`. The spec wins where they differ. Differences are listed in section 3.

## 1. Scope

**Goal.** A single-user iPhone app that logs water in bottles with at most 2 taps and nudges only when intake falls behind pace.

**Delivered in the spec's milestones (§7).** Work continues through v1.0 and stops for your review at the end. Each milestone also produces an installable file, so you can try it early if you want.

| Milestone | Contents |
|---|---|
| v0.1 | FillCore and tests, first-run setup, Today, Profile, local notifications with `LOG_FULL` / `MUTE_2H` |
| v0.2 | `LogBottleIntent`, Home and Lock Screen widgets, Shortcuts tab, Action Button / Back Tap / NFC guides |
| v0.3 | Live Activity and Dynamic Island, chimes, in-app haptics, Apple Health, Week tab |
| v1.0 | Metric units, custom bottle sizes, onboarding polish. TestFlight is deferred: it needs a paid account. |

A tab appears only once its screen exists, so v0.1 has no tab bar.

**Non-goals.** Accounts, servers, analytics, social, paywall, multi-beverage multipliers (§7). Also: iPad layout, a watchOS app (the Watch gets mirrored notifications), landscape, editing past days, and languages other than English.

**Prototype-only, not built.** Time slider, pace-math charts, "Simulate Nudge", "Yesterday" toggle, "Reset Day".

## 2. What cannot be built or verified on this PC

Checked 2026-12-30: Windows 11, no Swift, no WSL, no Docker. Xcode and the iOS SDK do not exist for Windows.

| Part | This PC today | This PC with Swift installed | GitHub macOS runner | Real iPhone |
|---|---|---|---|---|
| Write all source | Yes | Yes | n/a | n/a |
| FillCore build and tests | No | **Yes** | Yes | n/a |
| App, widget and SwiftData compile | No | No | **Yes** | n/a |
| Screens, flows, accessibility audit | No | No | **Yes**, simulator UI tests with screenshots | Final check |
| Notification planning, scheduling and actions | No | Planning only | **Yes**, simulator | Final check |
| Widget and Live Activity taps | No | No | Partly | **Required** |
| Focus/DND, Watch mirroring, sound and vibration feel | No | No | No | **Required** |
| Action Button, Back Tap, NFC sticker | No | No | No | **Required** |
| Live Activity 8-hour limit and mid-day restart | No | No | No | **Required** |
| Install file (IPA) | No | No | **Yes** | n/a |
| Signing and installing it | **Yes**, with a sideloading tool (2.1) | Same | No | Required |

- I cannot run the app or see it live. My UI evidence will be simulator screenshots and test results from GitHub.
- Real-iPhone items stay "not verified" until you run a short checklist that I will supply.
- **Swift on Windows** needs Visual Studio 2022 components and the Swift toolchain (6.4.4 is current). It is a large system install, so I will not do it without your approval.
- **Runner cost.** Standard runners are free for public repos. A private repo on GitHub Free includes $12 a month and macOS costs $0.062 a minute, so about 190 macOS minutes. FillCore tests run on Linux at $0.006 a minute.
- **Apple account.** Apple's capability table shows a free account supports App Groups and HealthKit, but **not** Time Sensitive Notifications. Free provisioning expires after 7 days.

### 2.1 Installing by sideload

The GitHub Mac runner builds an IPA file. You download it and install it from this PC with Sideloadly or AltStore, using a free Apple ID.

| Fact | Effect |
|---|---|
| Free signing lasts **7 days**, not 10 | Refresh weekly. Both tools can do it automatically while the PC and phone can reach each other. |
| 3 sideloaded apps at once, 10 App IDs per 7 days | Fill uses one app slot and two App IDs (app and widgets) |
| AltStore adds your team ID to the bundle ID and App Group ID | See D23. Without it, widgets could not see your data. |
| Time Sensitive Notifications need a paid account | PRO-8 stays hidden |
| AltStore's signing code lists App Groups but not HealthKit | Apple Health may not work when sideloaded. The app must say so plainly. |
| Deleting the app deletes its data. A later TestFlight build may have a different ID and count as a separate app. | History would not carry over. An export feature could fix this, but it is not in scope unless you ask. |

- You install the tool and enter your Apple ID yourself. I never need or handle your password. These are third-party tools, so a secondary Apple ID is the cautious choice.
- Recent iOS versions also need Developer Mode switched on.
- I found no source confirming that widgets and Live Activities survive sideloading. The first v0.2 and v0.3 builds test this.

## 3. Decisions and conflicts resolved

### Known issues you listed

| # | Problem | Decision |
|---|---|---|
| D1 | A 1:00 AM sleep time gives an 8:30 AM cutoff in the prototype, so the app is silent all day | If `sleep <= wake` on the clock, sleep belongs to the next calendar day. All math then uses real `Date`s. See 5.2. |
| D2 | Changing bottle size rewrites history (prototype: 48 oz becomes 64 oz) | Each log stores `ouncesSnapshot`. Totals are always the sum of ounces. `loggedBottles = sum(oz) / current bottleOz`. |
| D3 | The prototype's hit test is `min(4, target - 0.5)`, so a 5.5-bottle day passes at 4 | `hit = loggedOz >= targetOz - 0.5 * bottleOz`, using **that day's** stored target and bottle size. |
| D4 | The prototype's mute can run past the cutoff | `mutedUntil = min(now + 2h, cutoffStart)`. Mute does nothing at or after the cutoff. |
| D5 | The prototype escalates to 3 tiers, and "Persistent" repeats every 10 minutes | Two nudges per dry spell, the second at least 30 minutes after the first. "Persistent" is removed. See 5.4. |
| D6 | §7 lists `SNOOZE_20`; §3 and §5 forbid snooze and specify `MUTE_2H` | `MUTE_2H` only. No snooze exists anywhere, and lint blocks the word in source. |

### Further conflicts and gaps I found

| # | Finding | Decision |
|---|---|---|
| D7 | iOS does not run the app when a local notification is delivered, so `nudgeCountThisSpell` cannot be incremented | Store the planned nudges. The count is the number whose fire time has passed. |
| D8 | §2 schedules a buzz while on pace; §1 says nudge only when behind | Fire at the later of the spec's slot time and the moment pace drops below -0.35. |
| D9 | The prototype clears a mute when you log; the spec silences until `mutedUntil` | Spec wins: logging does not clear a mute. |
| D10 | The prototype requires "Lock in"; the spec says no confirmation | No lock-in button. The card collapses by itself. |
| D11 | Tapping the last filled bottle in the prototype deletes the whole last log, even a 2-bottle one | Decrement by one slot, trimming the newest logs first. |
| D12 | `dayKey` rolling at midnight breaks a 1:00 AM bedtime | Overnight schedules roll at the midpoint of sleep. Other schedules keep the spec's midnight. See Q6. |
| D13 | The feed shows "Live Activity" but `sourceRaw` has no such value | Add `liveActivity`. |
| D14 | §7 stores data privately in v0.1, then migrates to the App Group in v0.2 | Use the App Group from v0.1, so there is no migration to get wrong. |
| D15 | The spec does not say how a manual target interacts with the day's chips | The override replaces the baseline (weight and supplements). Workout, heat and alcohol still add to it. |
| D16 | `Models.swift` is in FillCore, but SwiftData would tie FillCore to Apple platforms | FillCore holds plain value types. SwiftData classes live in `FillStore/`. |
| D17 | "Past noon" collapse is wrong for someone who wakes at 10 PM | Collapse at the later of noon and wake + 4 h. The default schedule still collapses at noon. |
| D18 | A Live Activity cannot move its pace tick without a server push | Show pace as a system-driven timer bar from wake to cutoff. Pace is linear, so that bar is exactly the pace line. |
| D19 | The prototype never defines its colours | Use iOS semantic colours with a blue accent, orange for behind and green for met. Dark mode comes with this. |
| D20 | Age is collected but unused by the formula | Keep it, as the spec asks. The "How this is calculated" text says it does not change the target. |
| D21 | The prototype rounds heat and alcohol ounces; the spec does not | Spec wins. Only the base is rounded. |
| D22 | §2 gives no status before wake time | Treat as on pace. The first nudge is at wake + 30 min. |
| D23 | Sideloading tools rename the App Group | Try the configured ID first. If it is missing, read the real one from the app's embedded provisioning profile. If neither works, the app saves in its own folder and says that widgets are unavailable (approved 2026-12-31). A later install that has the group copies the history across once. |
| D24 | A fully unsigned build loses the list of capabilities the tool needs | CI signs the IPA ad hoc with its entitlements. The tool then re-signs it. |
| D25 | No App Group, so widgets cannot open the store | The app saves a summary for today and tomorrow in a Keychain group shared with the widgets: bottle count, target, bottle size, pace status and times (approved 2027-01-01). It stays on the device. It is replaced on every change and cleared on a new install before setup; deleting the app alone can leave it behind. |

## 4. Stack and architecture

| Choice | Why |
|---|---|
| Swift 6, SwiftUI, SwiftData, WidgetKit, ActivityKit, AppIntents | Required by the spec. No third-party runtime dependencies. |
| Minimum iOS 18 | Covers every API used and avoids the first SwiftData release. Your phone must run iOS 18 or later (Q1). |
| XcodeGen (build tool only) | An Xcode project cannot be created on Windows. A short `project.yml` generates it on the Mac runner. |
| Swift Testing, plus XCUITest for UI | Swift Testing ships in the toolchain and supports Windows. |

```
Fill/
  project.yml              XcodeGen definition
  FillCore/                Swift package, Foundation only
    Sources/FillCore/      HydrationEngine, NotificationPlanner, Models
    Tests/FillCoreTests/
  FillStore/               SwiftData models and HydrationStore
  FillIntents/             LogBottleIntent, UndoLogIntent
  FillApp/                 App, Features, Components, Services, Resources
  FillWidgets/             Widgets, Live Activity
  FillAppTests/  FillUITests/
  .github/workflows/ci.yml
```

`FillStore/` and `FillIntents/` are source folders compiled into both the app and widget targets, not frameworks. Tests sit inside the package because SwiftPM requires it.

```
Views / Intents / Notification actions
        |  commands
        v
   HydrationStore  --values-->  FillCore (pure)
        |  after a successful save
        v
   Notifications, widget reload, Live Activity, Health
```

**Rules**
1. FillCore is pure. It takes `now`, `Calendar` and values, and returns values.
2. Only `HydrationStore` writes data. Views receive value snapshots.
3. `LogBottleIntent` and `UndoLogIntent` adopt `LiveActivityIntent`, which runs them in the app's process even from a widget. That leaves one writer, and widgets only read. This needs a device check.
4. A log is saved first. If a side effect then fails, the log stays. Notifications, widgets and Health are all rebuilt from stored data on the next change or foreground.
5. Reschedules are serialized, so two quick taps cannot interleave "remove all" and "add".

**Scale.** A heavy user makes about 5,000 small rows a year. Queries fetch by `dayKey` for at most 7 days. Nothing more is needed.

## 5. Domain rules

### 5.1 Target

The formula is §2 exactly. With an override, `baseOz + creatineOz + loadingOz + proteinOz` is replaced by `manualTargetOverrideOz`.

Creatine loading counts for 7 day keys including the day it was switched on, then turns itself off. It changes at a day boundary, never mid-day.

### 5.2 Day window

```
overnight   = sleepMinutes <= wakeMinutes
rollover    = overnight ? (sleepMinutes + wakeMinutes) / 2 : 0
dayKey      = calendar date, taken after moving back past the rollover time
wake        = dayKey at wakeMinutes
sleep       = (overnight ? dayKey + 1 day : dayKey) at sleepMinutes
cutoffStart = max(wake + 60m, sleep - cutoffBuffer)
```

| Wake | Sleep | Buffer | Cutoff | Day rolls at |
|---|---|---|---|---|
| 7:30 AM | 11:30 PM | 90 | 10:00 PM | midnight |
| 7:30 AM | 12:00 AM | 90 | 10:30 PM | 3:45 AM |
| 9:00 AM | 1:00 AM | 90 | 11:30 PM | 5:00 AM |
| 10:00 AM | 3:00 AM | 90 | 1:30 AM next day | 6:30 AM |
| 10:00 PM | 2:00 PM | 90 | 12:30 PM next day | 6:00 PM |

- Wake and sleep must be at least 2 hours apart, so equal times are rejected.
- `Calendar` builds the times, so daylight-saving days stay correct.
- A log keeps the `dayKey` it was saved with. Later schedule or time-zone changes do not move it.

### 5.3 Status

Checked in this order, with a 0.01-bottle tolerance for fractions:

1. `goalMet`: nothing remaining
2. `quietWindow`: `now >= cutoffStart`
3. `muted`: `now < mutedUntil`
4. `behindPace`: delta < -0.35
5. `ahead`: delta > 0.35
6. `onPace`

### 5.4 Nudges

A **dry spell** ends when you log, when a mute expires, or when the next pace slot begins. Undoing a log brings its dry spell back, with the nudges already delivered. This follows §2 ("max 2 nudges per dry spell, then wait for next pace slot") and the §3 diagram. See Q3.

```
interval  = clamp(remainingMin / remainingBottles, 30m, 180m), to the nearest minute
crossing  = first whole minute at which delta < -0.35
floor     = max(now + 20m, wake + 30m, mutedUntil)

first     = max(floor, lastLog + interval, crossing)
follow-up = max(floor, first + 30m, crossing)
next slot = max(floor, follow-up + interval at that time)
```

- Anything at or after `cutoffStart` is dropped. If the goal is met, nothing is scheduled for today.
- The wake + 30 min anchor is the day's first nudge and **counts** toward that spell's two. It is the one nudge that ignores pace, as §3 requires.
- With no log yet today, the anchor is the first nudge.
- At most 6 nudges are pending, plus tomorrow's anchor, which is always kept. iOS allows 64. Tomorrow's later nudges fill any unused places in the 6, assuming no logs (Q4).
- With no log yet and a mute running past the anchor, the anchor waits for the mute to end. Fire times round up to the minute.
- Every log, undo, mute, chip or profile change and every foreground removes all pending nudges and plans again. A log also clears delivered nudges.

**Worked example.** Default profile, no logs, planned at 7:30 AM with cutoff 10:00 PM:

| Nudge | Time |
|---|---|
| Spell 1 | 8:00 AM (anchor), 8:38 AM |
| Spell 2 | 11:36 AM, 12:06 PM |
| Spell 3 | 2:18 PM, 2:48 PM |

**Known limit.** After the last planned nudge, the phone stays silent until something triggers a replan.

### 5.5 Week

- Bar heights and the average use ounces converted to the current bottle size, so they share one unit.
- Each day's `hit` uses its own stored target (D3).
- Days before first use are left out, so a new user sees "2 / 3", not "2 / 7". Later days with no logs count as zero.
- Today is included, as in the prototype.

## 6. Data model

Fields are as in §6 of the spec, with these changes:

| Model | Change | Reason |
|---|---|---|
| `DayContext` | Add `targetOzSnapshot`, `bottleOzSnapshot` | D3. Updated while the day is current, then frozen. |
| `DayContext` | Replace `nudgeCountThisSpell` with `plannedNudges` (fire time, 1st or 2nd) | D7 |
| `DayContext` | Drop `lastLogTimestamp` | Read it from the newest log, so undo cannot leave it wrong. |
| `DrinkLog` | `sourceRaw` gains `liveActivity` | D13 |

`dayKey` is unique. The schema is versioned from the first release. Snapshots are stored from v0.1, so Week has real history when it ships in v0.3.

**Alcohol carry-over.** When today's `DayContext` is created and yesterday's `drinkingToday` is true, set `alcoholLastNight = true`. The notice shows while both are true. Remove sets today's flag to false and brings the chip back.

## 7. Contracts

```swift
// FillCore
struct HydrationEngine {
    static func window(for now: Date, schedule: Schedule, calendar: Calendar) -> DayWindow
    static func target(profile: Profile, modifiers: DayModifiers, dayKey: DayKey) -> Target
    static func pace(logs: [LogEntry], target: Target, window: DayWindow,
                     mutedUntil: Date?, now: Date) -> Pace
    static func muteEnd(now: Date, window: DayWindow) -> Date?      // nil in the quiet window
    static func isHit(loggedOz: Double, targetOz: Double, bottleOz: Double) -> Bool
    static func edits(tappingSlot: Int, logs: [LogEntry], target: Target) -> [LogEdit]
}
struct NotificationPlanner {
    static func plan(_ input: PlanInput) -> [PlannedNudge]
}

// FillStore
@MainActor final class HydrationStore {
    func today() throws -> TodaySnapshot
    func week() throws -> WeekSnapshot
    func log(_ amount: LogAmount, source: LogSource) throws -> LogOutcome  // .logged(id) | .debounced(id)
    func undoLast() throws
    func undo(logID: UUID) throws -> Bool     // false if already gone
    func tapSlot(_ index: Int) throws
    func muteTwoHours() throws -> Date?
    func setModifier(_ modifier: Modifier, on: Bool) throws
    func dismissCheckIn() throws
    func save(_ draft: ProfileDraft) throws   // validates
}
```

**Errors.** The store throws one `StoreError`: `.unavailable`, `.saveFailed` or `.invalid(field, reason)`. Views turn it into text. Nothing fails silently.

**Validation, only where input enters**

| Input | Allowed |
|---|---|
| Weight | 80-400 lb |
| Age | 14-100 |
| Bottle | 16 / 24 / 32 / 40; custom 8-128 oz in v1.0 |
| Custom drink | 1-128 oz |
| Cutoff buffer | 30-180 min, in steps of 15 |
| Target override | 2 bottles up to 200 oz |

**Duplicate taps.** A log from any surface except the app itself is ignored within 1.5 s of the previous log. Two quick taps inside the app are treated as deliberate.

**Intent.** `LogBottleIntent(amount: .full | .half, source:)`. `source` defaults to Shortcut. The NFC guide tells you to pick "NFC tag", because iOS does not tell the app what triggered a shortcut.

## 8. Feature map

References are in `docs/reference/`. Their colours are placeholders I injected (D19). Use them for layout only.

### First-run setup (v0.1). Reference: `profile.png`; no onboarding design exists

| ID | Feature |
|---|---|
| SET-1 | Weight, age, bottle, wake/sleep and supplements, prefilled with the spec's defaults |
| SET-2 | Invalid field: inline message, cannot continue |
| SET-3 | Explain notifications, then ask permission. Declining still finishes setup. |
| SET-4 | Shown once. Quitting midway shows it again. |

### Today (v0.1). References: `today-checkin.png`, `today-behind-nudge.png`

| ID | Feature |
|---|---|
| TOD-1 | Check-in card with Workout, Hot / sweat, Alcohol last night, Drinking today and Electrolytes chips. The target updates at once. |
| TOD-2 | The card collapses after the first log, at the D17 time, or when closed. Edit reopens it. |
| TOD-3 | Alcohol carry-over notice, Remove button, hidden chip |
| TOD-4 | Electrolyte tip when alcohol, or workout plus heat, is on. Hidden once Electrolytes is on. |
| TOD-5 | Pace card: dot, title, next nudge time, fraction, ounces |
| TOD-6 | All six statuses from 5.3 display correctly. Muted shows when nudges resume. |
| TOD-7 | Bottle grid, 4-6 columns, wrapping, with a dashed half slot |
| TOD-8 | Tap an empty slot to fill up to it; tap the last filled slot to go down one |
| TOD-9 | +1 Bottle |
| TOD-10 | +½ Bottle |
| TOD-11 | Undo Last, disabled with no logs |
| TOD-12 | + Custom oz sheet with validation |
| TOD-13 | Logged-today feed: amount, source, time |
| TOD-14 | Empty: "No bottles logged yet" |
| TOD-15 | Over target: the count keeps rising, slots stay full |
| TOD-16 | Notifications off: banner. Links to Settings if denied; offers "Turn on nudges" if never asked. |
| TOD-17 | Refreshes on foreground and at rollover while open |

### Profile sheet (v0.1). Reference: `profile.png`

| ID | Feature |
|---|---|
| PRO-1 | Edit weight, age, bottle size, wake and sleep |
| PRO-2 | Creatine, loading and protein toggles with the spec's text |
| PRO-3 | Loading switches off after 7 days |
| PRO-4 | Quiet cutoff slider |
| PRO-5 | Nudge intensity: Gentle or Firm |
| PRO-6 | Target - / + in half bottles, and "Use calculated" |
| PRO-7 | "How this is calculated", including "not medical advice" |
| PRO-8 | Break through Focus, default off. Hidden in builds without the paid entitlement. |
| PRO-9 | Changing bottle size keeps logged ounces |
| PRO-10 | lb/kg and oz/mL switch (v1.0) |
| PRO-11 | Custom bottle size (v1.0) |
| PRO-12 | Caution text when the target is above 200 oz (v0.1, Q8) |

### Notifications (v0.1; chimes in v0.3). Reference: `today-behind-nudge.png`

| ID | Feature |
|---|---|
| NOT-1 | Nudges fire at the planned times (5.4) |
| NOT-2 | "Drank +24 oz" logs without opening the app. The label follows the bottle size. |
| NOT-3 | "Mute 2 hrs", capped at the cutoff |
| NOT-4 | Nothing in the quiet window, while muted or after the goal |
| NOT-5 | At most 2 per dry spell |
| NOT-6 | Tomorrow's wake + 30 min anchor, then its later nudges if places remain |
| NOT-7 | `.active` level by default, so Focus and DND silence it |
| NOT-8 | Gentle uses the soft chime for both nudges. Firm uses a stronger one for the follow-up. v0.1 uses the default sound. |
| NOT-9 | Tapping the body opens Today |

### Quick logging (v0.2). Reference: `shortcuts.png`

| ID | Feature |
|---|---|
| QCK-1 | Small and medium Home Screen widgets with +1 Bottle |
| QCK-2 | Circular and rectangular Lock Screen widgets that open the app |
| QCK-3 | Widgets update at pace changes, cutoff, mute end and rollover |
| QCK-4 | Widget before setup or on a read error: "Open Fill". Without an App Group, widgets read a summary from the Keychain (D25). If it cannot be saved, the Shortcuts tab says so with a code. |
| QCK-5 | Intent available to Shortcuts, Action Button and Back Tap |
| QCK-6 | Shortcuts tab: previews and setup steps, including the metal-bottle NFC warning |
| QCK-7 | Duplicate-tap protection |

### Live Activity, haptics, Health (v0.3). Reference: `shortcuts.png`, Live Activity only

| ID | Feature |
|---|---|
| LIV-1 | Lock Screen and expanded Dynamic Island with +½ and +1 |
| LIV-2 | "Logged +1" with a 6 s Undo and countdown bar |
| LIV-3 | Starts on foreground or log. A log restarts it if it is over 4 h old. |
| LIV-4 | Ends at goal or cutoff |
| LIV-5 | If it cannot start or is disabled, logging still works |
| HAP-1 | Rich haptic in the app on log |
| HLT-1 | Health toggle, permission request, denied state, and "not available in this install" |
| HLT-2 | Adds, edits and deletes are mirrored for the last 7 days without duplicates |

### Week (v0.3). Reference: `week.png`

| ID | Feature |
|---|---|
| WEK-1 | 7-day average |
| WEK-2 | Hit rate against each day's own target |
| WEK-3 | Bar chart; hit and missed days differ by more than colour |
| WEK-4 | First-week and no-data states |

### Whole app (every milestone)

| ID | Feature |
|---|---|
| APP-1 | Works offline. The app makes no network calls. |
| APP-2 | Store cannot open: error screen with Retry. Data is never deleted automatically. |
| APP-3 | A failed save shows an error and leaves the old value visible |
| APP-4 | Fits an iPhone SE. Content scrolls; log buttons stay pinned at the bottom, except at accessibility text sizes, where they scroll with the page so they cannot cover it. |
| APP-5 | Dynamic Type, VoiceOver labels, 44 pt targets, contrast, Reduce Motion |
| APP-6 | Dark mode |
| APP-7 | Loading: local reads are fast, so there is no spinner. Widgets use the system placeholder. |

### User flows

| ID | Flow |
|---|---|
| FLO-1 | Install, set up, first log |
| FLO-2 | Morning: anchor, chips, first log, card collapses |
| FLO-3 | Behind: nudge, follow-up, silence, next slot |
| FLO-4 | Nudge, log from the banner, plan resets |
| FLO-5 | Mute near bedtime, silent until morning |
| FLO-6 | 1:00 AM bedtime: a log at 12:30 AM counts for the same day |
| FLO-7 | Change bottle size mid-day |
| FLO-8 | Drinking today, then next-day carry-over and Remove |
| FLO-9 | Log by widget, Live Activity or NFC; the app shows it |

## 9. Tests

**FillCore**
- The spec's three reference targets: 4.5, 5.5 and 4.0 bottles
- Every row of the 5.2 table, daylight-saving days, time-zone change, equal wake and sleep
- Status order and values on each side of ±0.35
- The 5.4 example, exactly
- Property checks over many schedules and log patterns: nothing at or after the cutoff, nothing while muted, never 3 in a spell, never under 20 minutes from now, never more than 6 plus the anchor
- Mute at 9:00 PM ends at 10:00 PM; mute at 10:05 PM does nothing
- 48 oz logged, then bottle 24 to 32: 1.5 / 3.5 and still 48 oz
- A 5.5-bottle day: 5.0 is a hit, 4.5 is not
- Slot taps, including one 2-bottle log and odd custom amounts

**App (simulator).** Store reads and writes, unique day, carry-over, frozen snapshots, debounce, undo, failed save, pending notification contents, action handlers.

**UI (simulator).** FLO-1 to FLO-8, with a fixed clock from a debug-only launch argument. Screenshots on the smallest and largest iPhones, in dark mode and at the largest text size, plus Apple's accessibility audit.

**You, on an iPhone.** The "Required" rows of section 2.

## 10. Enforcement

| Banned or risky | Enforced by |
|---|---|
| UI or SwiftData in FillCore | The package builds on Linux, where those do not exist |
| `Date()` or `Calendar.current` in FillCore | SwiftLint rule |
| Data writes outside `FillStore/` | SwiftLint rule |
| Any "snooze" in source | SwiftLint rule |
| `.timeSensitive` or notification scheduling outside the scheduler | SwiftLint rule |
| `URLSession` or other networking | SwiftLint rule |
| `try!`, `as!`, force unwraps | SwiftLint, as errors |
| Data races | Swift 6 language mode |
| Warnings | Treated as errors in CI |

**CI jobs.** Linux: FillCore tests and lint. macOS: generate the project, build, run app and UI tests, upload screenshots and the IPA.

**Risks to test early on a device**
1. Live Activity start from an intent. Apple documents it, but developers report failures, including from Siri on iOS 27.3. LIV-5 is the fallback.
2. Hiding Undo after 6 s, since the app may be suspended. If the button lingers, a late tap is rejected and deletes nothing.
3. Widget taps running in the app process (rule 3 in section 4).
4. App Group lookup after sideloading (D23).

## 11. Repository

`https://github.com/HariKumaran0507/Fill` is public, with one README on `main`.

- Work is committed and pushed directly to `main`, as you asked. No branches or pull requests are needed.
- An App Store release through a paid account is a later decision, after you have used the sideloaded app.
- The PDF footer contains private Antigravity project links. The PDF and prototype stay out of the repo.
- Commits can use your GitHub no-reply address, so your email is not published.

## 12. Questions

### Answered

| # | Answer |
|---|---|
| Q1 | Sideload for now, no paid account (2.1) |
| Q2 | Repo is public, so standard Mac builds are free |
| Q3 | Try again at the next pace slot |
| Q5 | Stop for review once everything through v1.0 is done |

### Defaults, confirmed 2026-12-30

| # | Question | Default |
|---|---|---|
| Q1b | Does your iPhone run iOS 18 or later? Which model? | Yes; model not given yet. Dynamic Island needs an iPhone 14 Pro or newer model that has one; other phones still get the Lock Screen version. |
| Q4 | Also schedule tomorrow's later nudges, so a day when you never open the app gets more than one? The spec lists only the anchor. | Yes |
| Q6 | For a normal 11:30 PM bedtime, does a 12:30 AM drink count for the new day? | Yes, the spec's midnight |
| Q7 | Should Health count water from other apps? | No, send only, which avoids double counting |
| Q8 | The formula has no ceiling and can exceed 300 oz, which could be unsafe. Add a limit? | Show a caution above 200 oz without changing the number |
| Q9 | Install Swift on this PC? | No, use GitHub runners |
| Q10 | App identifier | `com.harikumaran0507.fill` |

## 13. Version 1.1 plan

Status: **approved 2027-01-02.**

**Goal.** The Live Activity appears at wake time without opening Fill, and an optional alarm covers the nudge you are most likely to miss. A short list of today's nudge times is included because it was asked for on day one.

**Non-goals.** Alarm for every nudge, snooze, choosing alarm sounds, a second Live Activity later in the day, new Siri commands.

### 13.1 Morning Live Activity

- When Fill is opened, or a log arrives from Siri, a widget or the Live Activity, Fill asks iOS to start the next one at the next wake time. It uses `Activity.request(... alertConfiguration:start:)`, iOS 26 or later.
- It starts with that day's target, including alcohol carry-over, and with anything logged since midnight, usually 0.
- A drink more than 3 hours before wake, such as at bedtime, does not start it early. A later one does, as before.
- Each change replaces the scheduled one, so there is never more than one waiting. It is kept when today's ends at the goal or cutoff.
- At wake time, if two exist, the next sync ends the extra one.
- iOS 18 to 25: unchanged, it starts when Fill is opened.

| Limit set by iOS | Effect |
|---|---|
| A start must be scheduled from the open app or a Live Activity intent | A whole day without opening Fill or logging means none the next morning. "Drank" on a nudge may not count. |
| An alert is mandatory | The phone shows a banner at wake time and may sound or vibrate |
| A Live Activity runs for about 8 hours | It can end mid-afternoon. As now, a log after 4 hours restarts it. |

### 13.2 Alarm

- Profile > Nudges: **Alarm if I miss a nudge**, off by default. Turning it on asks for iOS alarm permission.
- It replaces the **second** nudge of each dry spell, 30 minutes or more after the first. The first stays a normal nudge. Times and limits in 5.4 do not change, so there is no alarm at night, while muted or after the goal.
- Buttons: **Stop** and **Drank +24 oz** (follows the bottle size). Logging anywhere cancels it.
- AlarmKit alarms break through silent mode and Focus. There is no official vibrate-only option. Fill would use a silent sound file, so only the vibration is left. This needs testing on the iPhone (Q11).
- If permission is refused or an alarm cannot be set, that nudge is sent as a normal notification and Profile says why.
- Before iOS 26.1 the switch is hidden. If nudges are off, the switch says that no alarm can go off.
- The choice is kept in `UserDefaults`, not the database, so drink history needs no migration. Reinstalling turns it off.

### 13.3 Nudge list

Under "Next nudge" on Today, the remaining planned times for today, such as "Then 12:06 PM, 2:18 PM". Times only. Hidden when there are none, when muted to the cutoff, or when notifications are off.

### 13.4 Feature map additions

No visual reference exists for these. They reuse existing rows, text styles and the current Live Activity.

| ID | Feature |
|---|---|
| LIV-6 | Live Activity starts at wake time without opening Fill |
| LIV-7 | One scheduled at most; replaced on change; survives today's ending; no duplicate in the morning |
| ALM-1 | Switch, permission, refused state, hidden before iOS 26.1 |
| ALM-2 | The second nudge of a spell rings as an alarm and is not also sent as a notification |
| ALM-3 | Stop, and Drank, which logs without opening Fill |
| ALM-4 | Cancelled by a log, mute, goal or turning it off |
| ALM-5 | Falls back to a normal nudge |
| NOT-10 | Remaining nudge times on Today |
| FLO-10 | Evening log, sleep, Live Activity at wake, first log from it |
| FLO-11 | Miss a nudge, alarm, Drank, next nudge replanned |

### 13.5 Code, tests and checks

- `LiveActivityController` gains a scheduled start. Activities in the `pending` state no longer count as running.
- `AlarmScheduler` is new and is the only file allowed to import AlarmKit (lint rule). `NotificationScheduler` hands it second nudges when the switch is on. The planner does not change.
- Tests first, with fakes: every rule above, wake time changed, before wake, goal met, permission refused, iOS error. UI tests for the switch and the list, including largest text and dark mode.
- Only an iPhone can prove: the start at wake time, the alarm with a free Apple account, vibration on silent, and the alarm's buttons.

### 13.6 Risks

1. Apple's AlarmKit pages mention a permission text but no paid capability. One developer reported a signing error asking for one. If a free account cannot use it, ALM-5 applies.
2. Developers report that a scheduled start can create a second Live Activity. LIV-7 covers it.
3. Apple does not document how to cancel a scheduled Live Activity. The simulator test checks this first. If it cannot be cancelled, this plan comes back for approval.

### 13.7 Question

| # | Question | Answer |
|---|---|---|
| Q11 | Should the alarm vibrate only, or also play a sound out loud, even on silent? | Vibrate only, and keep vibrating until stopped. Developers report custom sounds playing once, so the iPhone test must check this. |
