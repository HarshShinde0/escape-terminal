# Online CTF, 5-player party, and leaderboards

Online play is opt-in. Offline mode runs locally with no server and no internet. When playing online, the client (`src/core/net.sh`) connects over HTTPS to `https://escape.covipel.dev` using `curl`.

## 1. Accounts for ranked runs and leaderboards

Create or sign in to an account to track runs on public leaderboards:

```bash
escape-terminal --register yourname   # create handle + password account (30-day session)
escape-terminal --login yourname      # log in from another machine
escape-terminal --logout              # revoke and remove saved session token
```

Credentials and session tokens are stored locally in `$XDG_STATE_HOME/escape-terminal/auth` (usually `~/.local/state/escape-terminal/auth` on Linux or `~/Library/Application Support/escape-terminal/auth` on macOS) with mode `0600`.

## 2. Solo CTF and ranked campaign

```bash
escape-terminal --ctf      # play server-hosted CTF rooms (5 rooms, 25 levels)
escape-terminal --online   # play the ranked campaign on the server
```

Level files are fetched one level at a time, and submitted door codes (`unlock CODE`), hints, and timers are tracked on the server.

## 3. 5-player party mode (race or co-op)

Host a private room (up to 5 players) and share the generated `CELL-XXXX` invite code:

```bash
# Host (requires a signed-in account):
escape-terminal --host --pack ctf --mode race
# or co-op shared progression:
escape-terminal --host --pack ctf --mode coop
```

Friends can join directly with the one-time code (no account signup needed for private parties):

```bash
escape-terminal --join CELL-7492
```

Inside a session, run `party` to see all 5 players' live room/level progress, hints, and elapsed time.

## 4. Leaderboards and custom server endpoint

```bash
escape-terminal --leaderboard global   # public ranked campaign standings
escape-terminal --leaderboard ctf      # public CTF standings
escape-terminal --leaderboard me       # your personal runs (signed-in)
```

To point the client at a custom API endpoint, pass `--api URL` or set `ESCAPE_API_URL`:

```bash
ESCAPE_API_URL=https://example.com escape-terminal --ctf
```
