# Habit Tracker

A complete, animated habit tracker built in Flutter. Onboarding you can play with, sign-in, streaks, moods and insights.

<p>
  <img src="docs/onboarding.gif" width="24%" alt="Onboarding: poke Dot, then throw your habits around">
  <img src="docs/today.png" width="24%" alt="Today: the day's habits and progress">
  <img src="docs/detail.png" width="24%" alt="One habit: streak and calendar">
  <img src="docs/insights.png" width="24%" alt="Insights: the week, moods and rates">
</p>

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.32 or newer. Made with 3.50.

```bash
flutter pub get
flutter run
```

Sign in with any name, any email and any 4 digits. It is a demo, so nothing is sent anywhere.

Only one package is used: `shared_preferences`, to save on the phone. Every animation is plain Flutter.

## Make it yours

| To change | Open |
|---|---|
| Colours and text styles | `lib/core/theme.dart` |
| Speed and feel of the animations | `M` in `lib/core/motion.dart` |
| The habits offered at the start | `starters` in `lib/core/store.dart` |
| The words in the onboarding | `_words` in `lib/features/onboarding/onboarding.dart` |
| Dot's looks | `lib/features/onboarding/dot.dart` |
| Logo | `lib/core/logo.dart`, with SVGs in `logo/` |
| App name | `ios/Runner/Info.plist` and `android/app/src/main/AndroidManifest.xml` |
| App id | Replace `com.example.habitTracker` (iOS) and `com.example.habit_tracker` (Android) |

## Before you publish an app with it

- **Sign-in is a demo.** Connect your own service in `_sendCode` and `_verify` in `lib/features/auth/sign_in.dart`.
- **Data stays on one phone.** To sync it, replace `load` and `_save` in `lib/core/store.dart`.
- **New accounts start with sample history.** For a clean start, take the history out of `_seed` in `lib/core/store.dart`.
- **Android release builds use the debug key.** Set up [your own signing](https://docs.flutter.dev/deployment/android#sign-the-app).

## What's inside

| Folder | What it does |
|---|---|
| `lib/core/` | Theme, saved data, motion, shared widgets, logo |
| `lib/features/launch.dart` | The logo draws itself |
| `lib/features/onboarding/` | Meet Dot, throw your habits around, take the first breath. `bubbles.dart` is the physics. |
| `lib/features/auth/` | Name and email, then a code |
| `lib/features/home/` | Today, habit pages, add and edit, moods |
| `lib/features/insights/` | Weekly chart, moods, 30-day rates |
| `lib/features/profile/` | Totals, start of day, sign out, restart the demo |
| `test/` | Run with `flutter test` |

It follows the phone's Reduce Motion and text size settings, and works with a screen reader.

## If something goes wrong

- **Running on a real iPhone asks for a team:** open `ios/Runner.xcworkspace` in Xcode, choose Runner, then Signing & Capabilities, and pick your team.
- **"Resource fork, Finder information" on a Mac:** iCloud tags files on the Desktop and in Documents. Move the project to another folder, such as `~/dev`.
- **See the onboarding again:** open Profile and tap Restart the demo.

## Licence

Free to use in your own personal and commercial apps. Please don't resell or republish the kit itself. See [LICENSE](LICENSE).

The fonts, Syne and Inter, have their own licence, the SIL Open Font License. It is in `fonts/`.
