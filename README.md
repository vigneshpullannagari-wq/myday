# My Day

Vignesh's personal-assistant iPhone app: day, school, gym, money and WHOOP recovery in one place.

**Install:** see [SETUP.md](SETUP.md).

## Tabs
- **Today**: a coach-style briefing built from recovery, tasks, study plan, workout and budget. Also quick actions (task, study timer, water, protein, expense, note), schedule, to-dos, habits, workout and money.
- **Calendar**: everything in one month view (events, study, due dates, gym days).
- **School**: to-dos by subject, plus its own study calendar, Pomodoro focus timer and hours per subject.
- **Gym**: your split (templates or custom), set/rep/weight logging, suggested weights (double progression), rest timer, PRs, progress charts.
- **More**: Money (budget, categories, paste a bank SMS), Habits (streaks, heatmaps, auto-ticked from WHOOP and study logs), Body (WHOOP trends: recovery, HRV, RHR, sleep stages, strain, workouts; Apple Health steps), Notes, Weekly review, Settings.

## Extras
Face ID lock · notifications (morning briefing, evening wrap-up, due dates, study start, timers) · Home and Lock Screen widgets · Study Live Activity / Dynamic Island · Siri & Shortcuts · JSON backup export.

## Build
GitHub Actions builds unsigned IPAs on every push to `main` (`.github/workflows/build-ipa.yml`) and publishes them to the **Latest build** release. SideStore signs them with your Apple ID.

Project is generated with XcodeGen (`project.yml`). Swift 5 / SwiftUI / SwiftData, iOS 18+.
