<div align="center">

# 👕 WearWhat

**A wardrobe and outfit planner with AI: photograph your clothes, get outfit suggestions for today's weather and your skin tone, and plan what to wear on a calendar.**

![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=flat&logo=Flutter&logoColor=white)
![Dart](https://img.shields.io/badge/dart-%230175C2.svg?style=flat&logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=flat&logo=supabase&logoColor=white)
![Google Gemini](https://img.shields.io/badge/Google%20Gemini-8E75B2?style=flat&logo=googlegemini&logoColor=white)
![OpenWeather](https://img.shields.io/badge/OpenWeather-EB6E4B?style=flat&logo=openweathermap&logoColor=white)

</div>

> DEPD course project at **Universitas Ciputra Surabaya** · Nov 2026 – present · Team Walisongo (6 members) · 🚧 In progress

## Overview

WearWhat helps people decide what to wear with the clothes they already own. Users photograph each item, and Gemini recognizes what it is. The app suggests outfits that fit the local weather and the user's skin tone, scores how well a combination matches, and lets users plan outfits on a calendar.

## Features

| Area | What it does |
| --- | --- |
| **Accounts** | Sign up and log in with email and password, or with Google (Supabase Auth) |
| **Onboarding** | Name, age, gender, height, and weight, then a selfie; Gemini detects the skin tone, which can also be chosen manually |
| **Add clothes** | Live camera preview (front or back, flash) or gallery; Gemini fills in the category and color, and on web the garment is cut out of the background in the browser |
| **Wardrobe** | Clothes by category (top, bottom, outer, shoes, hat, accessories) and saved outfits, with search by name |
| **Outfits** | Build outfits by hand or from an AI suggestion, with a live **match score** based on colors and skin undertone |
| **Weather** | Local weather from OpenWeather using the device location, or a city chosen manually |
| **Calendar** | Day and month views; plan outfits and activities per day, **Mark as Worn** with undo and a cooldown |
| **Trending** | This month's fashion trends, refreshed by a Supabase Edge Function that asks Gemini with Google Search |
| **Profile** | Edit profile and view your **Style Identity** |

Every table and the photo bucket use row-level security, so each user can only read and change their own data.

## Tech Stack

| | |
| --- | --- |
| App | Flutter (Dart), Material Design, Google Fonts |
| Backend | Supabase: Auth (email and Google), PostgreSQL, Storage, Edge Functions |
| AI | Google Gemini: clothing recognition, skin tone detection, outfit suggestions, trends |
| APIs | OpenWeather |
| Device | `camera`, `image_picker`, `geolocator` |
| Platforms | Android, iOS, and web |

## Getting Started

Requires Flutter 3.47 or newer and a Supabase project.

```bash
git clone https://github.com/WesleyGoey/WearWhat.git
cd WearWhat
flutter pub get
```

**1. Set up Supabase (once).** In the Supabase dashboard, open **SQL Editor → New query**, paste the contents of `supabase/schema.sql`, and click **Run**. For testing without confirmation emails, turn off **Confirm email** under **Authentication → Sign In / Providers → Email**. The Trending tab also needs the `refresh-trends` Edge Function; its deploy steps are at the top of `supabase/functions/refresh-trends/index.ts`.

**2. Add your keys.** Copy `env.example.json` to `env.json` in the project root (next to `pubspec.yaml`) and fill in:

| Key | Where to find it |
| --- | --- |
| `SUPABASE_URL` | Project Settings → API → Project URL |
| `SUPABASE_PUBLISHABLE_KEY` | Project Settings → API Keys → publishable key (or the anon key on older projects) |
| `GEMINI_API_KEY` | [Google AI Studio](https://aistudio.google.com/apikey) |
| `OPENWEATHER_API_KEY` | Your OpenWeather account → API keys |

`env.json` is git-ignored. Team members can ask Wesley for the shared one.

The weather card asks for location access on Home. The Gemini and OpenWeather keys are included in the app build, so restrict their usage and quota in each provider's console, and use a server-side proxy in production if the keys must stay private.

**3. Run the app:**

```bash
flutter run --dart-define-from-file=env.json
```

Without `env.json` the app still opens, but login shows "Supabase is not set up".

**Checks:**

```bash
flutter analyze
flutter test
```

## Project Structure

```text
lib/
├── app/        # Routes, router, and session
├── data/       # Supabase config, auth, AI service, repositories, outfit score, models
├── screens/    # auth, setup, home, wardrobe, add, calendar, trends, profile
├── theme/      # Colors and text styles
└── widgets/    # Shared UI components
supabase/
├── schema.sql  # Tables, row-level security policies, and storage bucket
└── functions/  # refresh-trends Edge Function
web/            # Web build, including the in-browser clothing cutout
```

More detail for the team, in Bahasa Indonesia: [PROJECT_GUIDE.md](PROJECT_GUIDE.md).

## Team Walisongo

[@Kenn-jpg](https://github.com/Kenn-jpg) · [@WesleyGoey](https://github.com/WesleyGoey) · [@TanggaRusakk](https://github.com/TanggaRusakk) · [@Sean-230](https://github.com/Sean-230) · [@nikiwoi](https://github.com/nikiwoi) · [@fenrir871](https://github.com/fenrir871)
