# How to play Escape Terminal

Start the game:

```bash
escape-terminal
```

Or run straight from the source tree:

```bash
bash ./escape-terminal
```

## Goal

You are trapped inside a five-room facility. Each room has five locked doors
(25 levels total), climbing from beginner shell basics to multi-step CTF
puzzles.

Every level builds a disposable sandbox directory. Use real Unix commands to
navigate tunnels, search logs, unlock file permissions, and decode payloads.
When you have the code or word token, type:

```
unlock 4821
```

Word codes ignore case (`unlock chmod` and `unlock CHMOD` both work).

## Sandbox rules

Commands run inside a temporary directory (`$TMPDIR`) that is deleted on exit.
Available commands:

```
cd pwd ls cat grep find head tail sort uniq wc cut tr base64 file
strings xxd od echo printf diff du stat chmod ./script
```

Pipes (`|`) are allowed. Blocked for safety:
- absolute paths (`/etc/passwd`)
- parent escapes above the room root (`..` inside pipes) and `~`
- redirection (`>`, `<`)
- command substitution (`$(...)` and backticks)
- commands outside the list (`rm`, `mv`, `awk`, `vi`, etc.)

## Useful moves

```bash
ls -la                  list all files, including hidden ones and permissions
cd .tunnel              enter a hidden directory (cd .. goes back up)
pwd                     print your current path inside the room
cat FILE                read a file
grep -rn WORD .         search recursively with line numbers
diff file_a file_b      compare two files
sort file | uniq -u     find the single non-duplicate line
find . -name "*.key"    find files matching a pattern
chmod +r .secret        grant read permission on a locked file
chmod +x run.sh         make a script executable, then run ./run.sh
cat FILE | base64 -d    decode base64 data
```

On macOS versions older than 13, `base64` uses `-D` instead of `-d` (and `base64` on macOS reads from stdin, so pipe `cat FILE | base64 -d`).

## In-game commands

- `help`: list game commands and sandbox tools
- `hint`: get a direct hint (counted in final rank)
- `look`: redraw the room scene and prompt
- `map`: check room progress, location, and stats
- `party`: show live 5-player party scores (in multiplayer mode)
- `board`: show the online leaderboard
- `restart`: reset the current level sandbox
- `clear`: clear the screen
- `unlock CODE`: test a code against the lock
- `quit`: exit the game

## Difficulty progression

1. **Cell 13** (Low): `ls`, `ls -a`, `cd`, `pwd`, `cat`, quoting, globs
2. **The Library** (Low-Medium): `grep` (`-r`, `-i`, `-l`), `diff`
3. **The Broken Logs** (Medium): pipes, `cut`, `tail -n 1`, `sort | uniq -u`, `wc -l`
4. **The Vault** (Medium-Hard): `chmod +r`, `chmod +x`, `find`, `base64`
5. **The Core** (Hard): multi-step CTF puzzles combining `find`, `chmod`, `sort -n`, `tr`, `cut`, `base64`

## Start menu, save state, and command history

When launched in an interactive terminal:
- **First run:** choose **START**, **NEW**, **ONLINE**, **RESET**, **CONTROLS**, or **QUIT**.
- **Returning run:** choose **RESUME** (pick up at your saved room and level), **NEW**, **ONLINE**, **RESET** (wipe save & history), **CONTROLS**, or **QUIT**.

Progress (`save`) and `bash>` command history (`history` for Up/Down arrow recall) are stored as plain text under:
- Linux / BSD / Git Bash: `~/.local/state/escape-terminal/` (or `$XDG_STATE_HOME/escape-terminal/`)
- macOS: `~/Library/Application Support/escape-terminal/`

Closing the game with `quit`, `Ctrl+C`, `Ctrl+D`, or closing the terminal window (`SIGHUP`) saves both your current room/level and command history. Only **RESET** or `--reset-save` deletes them.

Offline puzzle codes are generated fresh on each run and verified via salted SHA-256 hashes, so no static answers live in the level scripts.

From the CLI, `--new` starts fresh, `--resume` resumes immediately, and `--reset-save` clears saved files.

## Online CTF, party mode, and leaderboards

Online play connects to `https://escape.covipel.dev` using `curl`:

```bash
escape-terminal --register yourname            # create account (handle + password) for leaderboards
escape-terminal --login yourname               # log in on another machine
escape-terminal --logout                       # revoke current session token
escape-terminal --ctf                          # play 5 server-hosted CTF rooms (25 levels)
escape-terminal --online                       # play the ranked campaign on the server
escape-terminal --host --pack ctf --mode race  # create a 5-player party (or --mode coop)
escape-terminal --join CELL-7492               # join a friend's party with a 1-time code
escape-terminal --leaderboard global           # show global, ctf, or personal (me) rankings
```

In a party or CTF session, type `party` to see all 5 players' progress and `board` to check the leaderboard.

## Rank

| Rank | Hints used |
| --- | --- |
| S | 0 |
| A | 1 - 4 |
| B | 5 - 9 |
| C | 10 or more |
