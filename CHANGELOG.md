# Changelog

## 1.0.0 - 2026-12-05

Initial 1.0.0 release of Escape Terminal.

### Offline game and sandbox
- Split the Bash 4+ engine into `src/main.sh` and `src/core/` (`version.sh`, `ui.sh`, `scenes.sh`, `sandbox.sh`, `engine.sh`) with dynamic room discovery across `src/rooms/room1/` through `room5/` (25 levels total).
- Designed a progressive Low to Hard puzzle path covering `ls`, `cd`, `pwd`, `cat`, `grep`, `diff`, `cut`, `tail`, `sort`, `uniq -u`, `wc -l`, `find`, `chmod +r`, `chmod +x`, `./script`, `tr`, `base64`, and pipes.
- Generated fresh random codes per level at runtime and verified guesses against salted SHA-256 hashes (`LEVEL_HASH` and `LEVEL_SALT`) with zero static answers stored in `src/`.
- Hardened the command sandbox against path escapes (`/` `..` `~`), redirections, command substitutions, `sort -o`, dangerous `find` flags, and wildcard reads on locked files under `uid 0`.
- Added adaptive terminal rendering (UTF-8 box drawing with `--ascii`/`--plain` fallbacks, 256-color/16-color/`NO_COLOR` detection, terminal width scaling, per-room art, `look`, and `map` with OS/display info).
- Added persistent XDG/macOS state (`save`) and readline `history`, saved on `unlock`, `hint`, `quit`, `Ctrl+D`, `SIGINT`, `SIGTERM`, and `SIGHUP` terminal close.

### Online client, multiplayer, and leaderboards
- Added an opt-in `curl` HTTPS client (`src/core/net.sh`) connecting to `https://escape.covipel.dev` (`--online`, `--ctf`, `--host`, `--join`, `--leaderboard`, `--register`, `--login`, `--logout`, `--api`, plus in-game `party` and `board` commands).
- Added support for account registration/login (30-day session tokens for public `global` and `ctf` leaderboards) and 5-player private friend parties (`CELL-XXXX` one-time join codes in `race` or `coop` modes).

### Packaging, signing, and CI/CD
- Added [install.sh](install.sh) (`--prefix`, `--destdir`, `--uninstall`), man page (`man/escape-terminal.6`), and Bash tab completion (`completions/escape-terminal.bash`) for Linux, macOS, FreeBSD, OpenBSD, NetBSD, WSL, and Git Bash.
- Added packaging scripts under `packaging/` for per-architecture `.deb` packages (`amd64`, `arm64`, `armhf`, `i386`, `riscv64`, `ppc64el`, `s390x`), signed APT repositories, `noarch` `.rpm` + DNF repositories, Arch `PKGBUILD`, release tarballs with `SHA256SUMS`, GPG setup (`setup-gpg.sh`), and GitHub Pages publishing (`publish-gh-pages.sh`).
- Added `.github/workflows/ci.yml` (syntax, offline and online client integration tests, `shellcheck`, and `.deb`/`.rpm` container checks on Ubuntu, ARM64, Kali, and Fedora) and `.github/workflows/release.yml` (tagged GitHub Releases and GitHub Pages deployment).
