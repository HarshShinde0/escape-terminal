<p align="center">
  <img src="assets/escape-terminal.png" alt="Escape Terminal" width="180">
</p>

<h1 align="center">Escape Terminal</h1>

<p align="center">
  <a href="https://github.com/HarshShinde0/escape-terminal/actions/workflows/ci.yml"><img src="https://github.com/HarshShinde0/escape-terminal/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/HarshShinde0/escape-terminal/releases/tag/v1.0.0"><img src="https://img.shields.io/badge/release-v1.0.0-0969da.svg" alt="Release"></a>
  <a href="https://www.gnu.org/software/bash/"><img src="https://img.shields.io/badge/Bash-4.0%2B-4EAA25.svg?logo=gnu-bash&logoColor=white" alt="Bash 4.0+"></a>
  <a href="https://harshshinde0.github.io/escape-terminal/"><img src="https://img.shields.io/badge/APT%20%2F%20RPM-GitHub%20Pages-222222.svg?logo=githubpages&logoColor=white" alt="GitHub Pages"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
</p>

An escape-room puzzle game played inside your terminal with real Bash commands.

Every level builds a temporary sandbox folder full of notes, logs, locked scripts, and hidden directories. Use `ls`, `cd`, `grep`, `find`, `chmod`, `base64`, and pipes to uncover the code, then run `unlock CODE` to open the door.

```
╔════════════════════════════════════════════════════════════════════════╗
║ Escape Terminal  |  terminal bash escape room  |  v1.0.0               ║
╚════════════════════════════════════════════════════════════════════════╝

╔════════════════════════════════════════════════════════════════════════╗
║ ROOM 1/5  Cell 13                                                      ║
║ LEVEL 1/5  Lights On                                                   ║
╚════════════════════════════════════════════════════════════════════════╝
  [▸] [░] [░] [░] [░]   [░░░░░░░░░░░░░░░░░░░░]  0/25 solved

  ┌──────────────┐   Locks: ● ○ ○ ○ ○
  │  CELL 13     │   [ 1 2 3 ]
  │  ║  ║  ║  ║  │   [ 4 5 6 ]
  └──────────────┘   [ ? ? ? ? ]

bash> ls
README.txt  junk.dat  key.txt  notes.txt
bash> cat key.txt
DOOR CODE: 4821
bash> unlock 4821

* click *  The lock opens.
```

Requires `bash` 4.0+ and standard Unix utilities. No Python, ncurses, or external libraries are needed, and graphics automatically adjust to UTF-8, 256-color, 16-color, or plain ASCII terminals.

## Install

### Ubuntu, Debian, and Kali Linux

```bash
curl -fsSL https://harshshinde0.github.io/escape-terminal/key.asc \
  | sudo gpg --dearmor -o /etc/apt/keyrings/escape-terminal.gpg
echo "deb [signed-by=/etc/apt/keyrings/escape-terminal.gpg] https://harshshinde0.github.io/escape-terminal/apt stable main" \
  | sudo tee /etc/apt/sources.list.d/escape-terminal.list
sudo apt update
sudo apt install escape-terminal
```

### Fedora, RHEL, Rocky, and openSUSE

```bash
curl -fsSL https://harshshinde0.github.io/escape-terminal/rpm/escape-terminal.repo \
  | sudo tee /etc/yum.repos.d/escape-terminal.repo
sudo dnf install escape-terminal
```

### Arch Linux

```bash
cd packaging/arch
makepkg -si
```

### macOS, FreeBSD, OpenBSD, WSL, and Git Bash

```bash
./install.sh
```

Or run directly from the repo without installing:

```bash
bash ./escape-terminal
```

Works on `amd64`, `arm64`, `armhf`, `i386`, `riscv64`, `ppc64el`, and `s390x`.

## How to play

Start the game with `escape-terminal`. Move around and search files using standard Unix commands:

```bash
ls -la                      list files, hidden dot files, and permissions
cd .tunnel                  enter a hidden folder (cd .. goes back)
grep -r CODE .              search inside subfolders
find . -name "*.key"        locate files by name
chmod +r .vault_key         unlock read permission
chmod +x gate_check.sh      make a script executable, then run ./gate_check.sh
cat vault.b64 | base64 -d   decode base64 files
```

### In-game commands

| Command | Action |
| --- | --- |
| `help` | show game commands and allowed shell tools |
| `hint` | get a hint for the current level |
| `look` | redraw the room and story |
| `map` | show room progress, stats, and system display mode |
| `restart` | reset the current level files |
| `unlock CODE` | try a code against the door |
| `party` | show live 5-player scores (online party mode) |
| `board` | show the online leaderboard |
| `quit` | save and exit |

## Rooms

### Offline campaign (5 rooms, 25 levels)

| Room | Name | Difficulty | Skills |
| --- | --- | --- | --- |
| 1 | Cell 13 | Low | `ls`, `ls -a`, `cd`, `pwd`, `cat`, quoting, wildcards |
| 2 | The Library | Low-Medium | `grep` (`-r`, `-i`, `-l`), `diff` |
| 3 | The Broken Logs | Medium | pipes, `cut`, `tail`, `sort \| uniq -u`, `wc -l` |
| 4 | The Vault | Medium-Hard | `chmod +r`, `chmod +x`, `find`, `base64` |
| 5 | The Core | Hard | multi-step pipelines (`find` + `chmod` + `sort -n` + `tr` + `base64`) |

### Online CTF & multiplayer (opt-in)

Play server-hosted CTF rooms (5 separate rooms, 25 levels) or race with up to 5 friends:

```bash
escape-terminal --register yourname            # create account (handle + password) for leaderboards
escape-terminal --login yourname               # log in from any machine
escape-terminal --ctf                          # play server-only CTF rooms
escape-terminal --host --pack ctf --mode race  # create a 5-player party (or --mode coop)
escape-terminal --join CELL-7492               # join a friend's party (1-time code, no signup needed)
escape-terminal --leaderboard global           # view global, ctf, or personal (me) rankings
```

## Saving & privacy

- Level puzzle files live in a temporary folder under `$TMPDIR` (`/tmp`) and are deleted on exit. Your real files are never touched.
- Offline progress and command history are saved in `~/.local/state/escape-terminal/` (or `~/Library/Application Support/escape-terminal/` on macOS), including when closing the terminal window (`SIGHUP`).
- Offline levels generate fresh random codes on each run and verify guesses via salted SHA-256 hashes. Online CTF and party runs verify codes on `https://escape.covipel.dev`.

## Useful flags

- `--resume` / `--new` / `--reset-save`: manage local save state
- `--room N --level N`: jump to a specific offline room and level
- `--no-color` / `--ascii` / `--plain`: adjust terminal output (`NO_COLOR` is also supported)

## Documentation

- [Gameplay manual](docs/HOW_TO_PLAY.md)
- [Online CTF and party setup](docs/ONLINE_SETUP.md)
- [Packaging and GPG signing](docs/PACKAGING.md)
- [Contributing](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)

## License

MIT. See [LICENSE](LICENSE).
