# Project brief: Gulf party game ("majlis", working name)

Read this first. It sums up decisions made with the owner before this project existed.

## Owner
- Speaks Levantine Arabic. **Always reply in Arabic (Levantine).**
- Android developer who knows Flutter; not a game developer yet.
- Also runs a separate project, Rehla (a tourism app). Keep this game fully separate from it: own repo, own Firebase project, no shared servers.

## The idea
- An **original party game played on one phone passed around a group** (majlis / diwaniya / istiraha gatherings).
- Target market: **Gulf first (Saudi especially), then Jordan.**
- Rounds / segments (draft, to be refined together):
  - "مين فينا اللي…؟" (who among us…?) voting.
  - Act out a word without saying it.
  - Finish the proverb (Gulf + Levantine proverbs).
  - Trivia about the Gulf and Jordan.
- What makes it spread:
  - It's played together, so every session introduces new people to it.
  - Gulf dialect and culture.
  - A shareable result card for Snapchat / TikTok.
  - Seasonal content packs.
- **Deadline goal:** a polished first version before **Ramadan 2027 (around mid-February 2027)**, with a Ramadan pack. Today is about 2026-12-09.
- Must be **original**: no copying an existing game's name, characters, art, or rules wholesale. Inspiration from a genre is fine.

## Tech decisions
- **Flutter** for the app.
  - Animations: flutter_animate / implicit animations.
  - **Rive** for the interactive host character.
  - **Lottie** for ready-made effects.
  - **Flame** only if a real-time action segment is added.
- **Firebase, no custom server:**
  - Firestore: downloadable question packs, cached offline.
  - Analytics, Crashlytics, Remote Config, Cloud Messaging.
- **Offline-first:** a base question set ships inside the app.
- **Monetization:**
  - AdMob ads.
  - "No ads" purchase and paid content packs via Google Play / App Store in-app purchases.
- The Flutter project was created with `flutter create --org com.majlisgame --project-name majlis --platforms android,ios`. The package id can still change before the first release.

## Art
- Start with **ChatGPT Plus image generation**:
  - backgrounds, icons, card art, store images;
  - trying out character concepts.
- Rules for generated art:
  - Fix **one style prompt** and reuse it in every request (e.g. "flat vector, bold outlines, warm colors, Gulf/Arabic theme").
  - Make a character sheet first, so the character stays consistent.
  - Ask for transparent-background PNGs.
- **Never put Arabic text inside images** (generators garble it). All text is rendered in Flutter.
- Later, pay a designer once for the **main host character**, split into parts for Rive animation.

## Suggested next steps
1. Agree on:
   - the game name;
   - the host character concept;
   - the final list of rounds and their rules.
2. Build a quick **prototype screen**: a question card that flips, a countdown timer, a win celebration. The owner wants to feel it on the emulator early.
3. Write the base content set (questions/proverbs) in Gulf dialect.
4. Set up Firebase and the content pipeline.
