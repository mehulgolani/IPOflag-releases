# IPO Flag

Shows which Indian IPOs to apply for, by grey market premium (GMP), and which close today.

- `site/` is the app. It opens in any browser and can be added to a phone's home screen.
- `tools/update.py` collects the figures into `site/data.json`. It needs only Python 3.
- `.github/workflows/update.yml` runs that every 30 minutes on weekdays and puts the site online with GitHub Pages.

The rating limits (50%, 20%, 2%) are on the second line of `site/app.js`.

Figures come from InvestorGain, reviews from Chittorgarh. GMP is unofficial. Nothing here is financial advice.
