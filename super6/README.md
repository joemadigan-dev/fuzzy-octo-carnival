# Super6 auto-player

Plays [Sky Sports Super6](https://super6.skysports.com/) at 10am UK time on Tuesdays and
Saturdays, late enough for Quick Picks to reflect what other players have picked.

What it does on each run:

1. Opens Super6 and clicks **Allow Necessary Only** on the cookie banner.
2. Clicks **Login / Register**, dismisses the cookie banner again if it shows, and signs in.
3. If **View Predictions** is showing, the round is already played, so it stops.
4. If **Play for Free** is showing, it clicks it, clicks **Quick Picks**, types **3** in
   Golden Goal and clicks **Submit Predictions**.
5. If neither button shows, no round is open, so it stops.

Screenshots of each step are saved in `artifacts/` (and attached to each GitHub run).

## Setup (Mac)

Open Terminal and paste:

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/joemadigan-dev/fuzzy-octo-carnival/claude/stock-market-dashboard-Ygfdf/super6/install-mac.sh)"
```

It downloads the player to `~/super6-player`, installs what it needs, asks for the Super6
login (stored in the macOS Keychain, never in a file), schedules a run at 10:00 on Tuesdays and Saturdays,
and does one test run that stops before Submit Predictions. If the Mac is asleep at 10:00,
it runs when the Mac wakes. Log: `~/super6-player/logs/super6.log`.

Node.js must be installed first (https://nodejs.org, LTS). The installer opens that page if it's missing.

### A second account

Each extra account gets its own Keychain login, schedule, log and screenshots. From
`~/super6-player`:

```
PROFILE=joe HOUR=11 GOLDEN_GOAL=5 ./setup-mac.sh
```

Log: `logs/joe.log`, screenshots: `artifacts/joe/`. Stop it with
`launchctl unload ~/Library/LaunchAgents/com.super6.player.joe.plist`.

To update without a test login, put `SKIP_TEST=1 ` in front of the install line.

To stop it: `launchctl unload ~/Library/LaunchAgents/com.super6.player.plist`

## GitHub Actions (manual only)

The Sky Bet login page is behind Cloudflare, which blocks GitHub's servers, so the daily
GitHub schedule is switched off. The workflow can still be run by hand from the Actions tab.

## Running by hand

```
SUPER6_USERNAME=... SUPER6_PASSWORD=... DRY_RUN=true npm run play
```

`DRY_RUN=true` stops just before Submit Predictions. `HEADLESS=false` shows the browser.

## Selector guesses

The Sky Bet login form and the Golden Goal box could not be inspected without logging in,
so the script tries several likely selectors for: the username field, the password field,
the login submit button, the Golden Goal input, and the post-submit confirmation. These
are marked `GUESS` in `play.mjs`. The cookie banner, Login button and Play for Free button
were checked on the live site.
