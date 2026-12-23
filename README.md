# IPO Flag

Shows which Indian IPOs to apply for, by grey market premium (GMP), and which close today.

- `site/` is the app. It opens in any browser and can be added to a phone's home screen.
- `tools/update.py` collects the figures into `site/data.json`. It needs only Python 3.
- `.github/workflows/update.yml` runs that and puts the site online with GitHub Pages.
- `.github/workflows/clock.yml` with `tools/clock.py` starts it every 30 minutes on weekdays, 8:47 am to 7:17 pm India time.

The rating limits (50%, 20%, 2%) are on the second line of `site/app.js`.

The app runs from [IPOflag-releases](https://github.com/mehulgolani/IPOflag-releases): the updates and the website live there. Project-6-IPO-Flag is a private backup of the same files, so its figures are not refreshed.

GMP comes from InvestorGain and Alphave, and the lower one counts. Other figures come from InvestorGain, reviews from Chittorgarh. GMP is unofficial. Nothing here is financial advice.

## Android app

Open https://mehulgolani.github.io/IPOflag-releases/IPO-Flag.apk on an Android phone (8.1 or newer) and install it. It shows the same site, so new features appear by themselves. A new file is needed only when the Android part in `android/` changes.

To release a new Android version: raise `versionCode` and `versionName` in `android/app/build.gradle`, `BUILT` in `Updater.java`, and `NEWEST` and `NEWNAME` in `site/app.js`. Build it with the same signing key and copy it to `site/IPO-Flag.apk`. Installed apps then offer the update.

## Google backup
Android app 1.4 and later can keep a backup in the hidden app folder of the person's own Google Drive. It works once a Google Cloud project has the Google Drive API turned on and an Android OAuth client with package `app.ipoflag` and SHA-1 `97:73:22:A5:FA:E4:CA:13:1D:57:73:3D:A1:14:B7:96:6F:E9:A5:71` (the signing key's fingerprint). Publish the app under Audience, or sign-in can expire every 7 days. No client ID or secret goes into the app.
