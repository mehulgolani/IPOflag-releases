# IPO Flag

Shows which Indian IPOs to apply for, by grey market premium (GMP), and which close today.

- `site/` is the website. It opens in any browser and can be added to a phone's home screen.
- `lib/` and `android/` are the Android app.
- `tools/update.py` collects the figures into `site/data.json`. It needs only Python 3.
- `tools/about.py` is part of it: what each company says about itself, and the risks from its official offer document, into `site/about.json`.
- `server/` answers typed questions about an IPO with a free AI (Cloudflare Workers AI). It answers only the owner and people with a code. The owner signs in with Google (Settings, Google backup) and then sees the admin panel in Settings, which makes the codes, shows who uses them, and switches them off. The app and the server know the owner by `OWNER`, a print of the address, in `tools/update.py` and `server/wrangler.toml`. Others type their code on a page that seven taps on the icon at the end of Settings open. Everyone else sees only the ready questions. Its address is `AI` in `tools/update.py` and, for the website, in the `Content-Security-Policy` of `web/index.html`. The codes are kept as prints in the Durable Object `Codes`; never delete that class. What speaks for and against an IPO is worked out in `points`, never by the AI. `node --test server/worker.test.mjs` checks it.
- `.github/workflows/update.yml` runs that and puts the site online with GitHub Pages.
- `.github/workflows/clock.yml` with `tools/clock.py` starts it every 15 minutes, day and night, weekends included.

The rating limits (50%, 20%, 2%) are on the second line of `site/app.js`.

The app runs from [IPOflag-releases](https://github.com/mehulgolani/IPOflag-releases): the updates and the website live there. IPOflag-P6 is a private backup of the same files, so its figures are not refreshed.

GMP comes from InvestorGain and Alphave, and the lower one counts. Other figures come from InvestorGain, reviews from Chittorgarh. GMP is unofficial. Nothing here is financial advice.

## Android app

Open https://mehulgolani.github.io/IPOflag-releases/IPO-Flag.apk on an Android phone (8.1 or newer) and install it.

From version 2.0 the app is written in Flutter and draws its own screens. It only fetches the figures (`site/data.json`), so a change to the website no longer changes the app. An iPhone app can later be built from the same code.

- `lib/core/` works out ratings, dates and order, the same as `site/app.js`. `test/same_test.dart` compares the two.
- `lib/app/` keeps what the person saved and does the work: figures, allotment check, backup, updates.
- `lib/ui/` draws the screens.
- `android/` has what only Android can do: reminders, Google sign-in, the password lock and installing updates.

`flutter test` runs all checks. `PICTURES=folder flutter test test/pictures_test.dart` draws every screen into a folder.

To release a new version:

1. Raise `version` in `pubspec.yaml` (also the number after `+`) and `version` in `lib/main.dart`.
2. Build it with the signing key: `IPOFLAG_KEY=… IPOFLAG_PASS=… flutter build apk --release --target-platform android-arm,android-arm64`. Phones refuse an update signed with another key, so keep that key safe.
3. Copy `build/app/outputs/flutter-apk/app-release.apk` to `site/IPO-Flag.apk`, and put its number, name and size in bytes in `site/app.json`. Installed apps then offer the update.
4. For phones that still have version 1, also raise `NEWEST` and `NEWNAME` in `site/app.js`.

## Google backup
Android app 1.4 and later can keep a backup in the hidden app folder of the person's own Google Drive. It works once a Google Cloud project has the Google Drive API turned on and an Android OAuth client with package `app.ipoflag` and SHA-1 `97:73:22:A5:FA:E4:CA:13:1D:57:73:3D:A1:14:B7:96:6F:E9:A5:71` (the signing key's fingerprint). Publish the app under Audience, or sign-in can expire every 7 days. No client ID or secret goes into the app.
