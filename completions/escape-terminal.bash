# bash completion for escape-terminal
# shellcheck shell=bash

_escape_terminal() {
  local cur prev
  COMPREPLY=()
  cur="${COMP_WORDS[COMP_CWORD]}"
  prev="${COMP_WORDS[COMP_CWORD - 1]:-}"

  case "$prev" in
    --room | --level)
      mapfile -t COMPREPLY < <(compgen -W "1 2 3 4 5" -- "$cur")
      return 0
      ;;
    --pack)
      mapfile -t COMPREPLY < <(compgen -W "campaign ctf" -- "$cur")
      return 0
      ;;
    --mode)
      mapfile -t COMPREPLY < <(compgen -W "race coop" -- "$cur")
      return 0
      ;;
    --leaderboard)
      mapfile -t COMPREPLY < <(compgen -W "global ctf me" -- "$cur")
      return 0
      ;;
  esac

  if [[ "$cur" == -* ]]; then
    mapfile -t COMPREPLY < <(compgen -W "-h --help -V --version --room --level --resume --new --reset-save --list-rooms --no-color --ascii --plain --api --register --login --logout --online --ctf --host --join --pack --mode --leaderboard" -- "$cur")
  fi
}

complete -F _escape_terminal escape-terminal
