# IPO Flag

Shows which Indian IPOs to apply for, by grey market premium (GMP), and which close today.

- `site/` is the app. It opens in any browser and can be added to a phone's home screen.
- `tools/update.py` collects the figures into `site/data.json`. It needs only Python 3.
- `.github/workflows/update.yml` runs that every 30 minutes on weekdays and puts the site online with GitHub Pages.

The rating limits (50%, 20%, 2%) are on the second line of `site/app.js`.

The app runs from [IPOflag-releases](https://github.com/mehulgolani/IPOflag-releases): the updates and the website live there. Project-6-IPO-Flag is a private backup of the same files, so its figures are not refreshed.

GMP comes from InvestorGain and Alphave, and the lower one counts. Other figures come from InvestorGain, reviews from Chittorgarh. GMP is unofficial. Nothing here is financial advice.

## Android app

Open https://mehulgolani.github.io/IPOflag-releases/IPO-Flag.apk on an Android phone (8.1 or newer) and install it. It shows the same site, so new features appear by themselves. A new file is needed only when the Android part in `android/` changes.

To release a new Android version: raise `versionCode` and `versionName` in `android/app/build.gradle`, `BUILT` in `Updater.java`, and `NEWEST` and `NEWNAME` in `site/app.js`. Build it with the same signing key and copy it to `site/IPO-Flag.apk`. Installed apps then offer the update.
