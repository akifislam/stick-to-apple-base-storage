# Stick to Apple Base Storage

Bought the base storage model because the upgrade felt like highway robbery? Same here. Apple charges a fortune for every extra 256GB, so instead of paying up, I wrote a script to fight back against the clutter instead.

**Mac Space Cleaner** is a single-click script that scans your Mac for the usual suspects silently eating your disk space and lets you clear them out — safely, and only with your permission.

## What it cleans

It walks through your drive category by category, shows you exactly what it found and how much space it's taking up, and asks a `[y/N]` before touching anything:

- **Final Cut Pro project bundles** (`.fcpbundle` / `.fcpproject`) in Movies, Desktop, and Documents
- **Duplicate PDFs** — keeps your latest 5 versions of each file, clears the rest
- **"Short" video clips** — `.mp4` files with "Short" in the name (TikTok/Reels exports pile up fast)
- **Loose `.app` installers** sitting in Downloads or on the Desktop (never touches `/Applications`)
- **Downloads graveyard** — files untouched for 1+ year
- **App caches** (`~/Library/Caches`)
- **System logs** (`~/Library/Logs`)
- **Browser caches** — Chrome, Firefox, Brave, Edge, Opera, Safari, Chromium
- **iOS/iPadOS device backups**
- **Xcode leftovers** — DerivedData, Archives, Simulator caches
- **Developer tool caches** — npm, yarn, pip, CocoaPods, Gradle, Maven, Cargo
- **Trash**

Every step is optional, every deletion is logged, and a full report lands on your Desktop when it's done.

## Why

Apple's storage upgrades cost hundreds of dollars for space you're probably wasting on stale caches, duplicate downloads, and old backups. Before you pay for more storage, find out how much you can get back for free.

## Usage

1. Download `SpaceCleaner.command`
2. Double-click it on your Desktop
3. Answer `y` or `n` to each cleanup step
4. Check the generated log file for a full breakdown of what was freed

> Review the prompts as you go — this script deletes files, so make sure you're comfortable with each category before saying yes.

## Disclaimer

Use at your own risk. Back up anything important before running cleanup scripts. This script does not touch `/Applications`, but it does permanently delete matched files elsewhere — read each prompt carefully.
