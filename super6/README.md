# Super6 auto-player

Plays [Sky Sports Super6](https://super6.skysports.com/) every day at 10am UK time
so a round is never missed.

What it does on each run:

1. Opens Super6 and clicks **Allow Necessary Only** on the cookie banner.
2. Clicks **Login / Register**, dismisses the cookie banner again if it shows, and signs in.
3. If **View Predictions** is showing, the round is already played, so it stops.
4. If **Play for Free** is showing, it clicks it, clicks **Quick Picks**, types **3** in
   Golden Goal and clicks **Submit Predictions**.
5. If neither button shows, no round is open, so it stops.

Screenshots of each step are saved in `artifacts/` (and attached to each GitHub run).

## Option A: GitHub Actions (nothing to keep switched on)

1. In the repo, open **Settings > Secrets and variables > Actions > New repository secret**.
2. Add `SUPER6_USERNAME` (your Sky login) and `SUPER6_PASSWORD`.
3. Open **Actions > Super6 auto-play > Run workflow**, tick *dry run*, and run it once to test.

It runs at 09:00 and 10:00 UTC daily (10am UK in both summer and winter time; the
second run simply sees the round is already played).

**Known risk:** the Sky Bet login page sits behind Cloudflare, which blocked a test
from a cloud server. GitHub's servers may be blocked the same way. If a run fails with
"blocked this connection (Cloudflare)", use Option B.

## Option B: your Mac

From this `super6` folder, run `./setup-mac.sh` once. It installs what's needed, asks for
the login (stored in the macOS Keychain, never in a file), and schedules a run at 10:00
every day. If the Mac is asleep at 10:00 it runs when the Mac wakes. Log: `logs/super6.log`.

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
