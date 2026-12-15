#!/usr/bin/env bash
# setup.sh — initialize / deinitialize this dotfiles repo.
#
# Intended for a clean Linux install or a Linux-based dev container.
# Works without network access and never overwrites existing files silently:
# anything in the way is moved into a timestamped backup directory first.
#
# Usage:
#   ./setup.sh init [--dry-run]             Create symlinks for all managed configs
#   ./setup.sh deinit [--restore] [--dry-run]
#                                           Remove symlinks created by this repo
#   ./setup.sh status                       Show current link state
#
# Environment:
#   XDG_CONFIG_HOME   base config dir (default: ~/.config)

set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
CONFIG_SRC="$REPO_DIR/config"
DEST_ROOT="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_ROOT="$HOME/.dotfiles-backup"
LATEST_FILE="$BACKUP_ROOT/LATEST"
DRY_RUN=0

# Managed entries: "<source relative to repo>|<dest relative to $DEST_ROOT>"
MAPPINGS=(
  "config/git|git"
  "config/nvim|nvim"
)

log()  { printf '  %s\n' "$*"; }
warn() { printf '  warning: %s\n' "$*" >&2; }

# Run a mutating command, or just report it in --dry-run mode.
do_cmd() {
  if [ "$DRY_RUN" -eq 1 ]; then
    log "dry-run: $*"
  else
    "$@"
  fi
}

# True if $1 is a symlink pointing inside this repo's config/ directory.
is_managed_link() {
  local dst="$1" target
  [ -L "$dst" ] || return 1
  target="$(readlink -- "$dst")" || return 1
  case "$target" in
    /*) ;;
    *) target="$(cd -P -- "$(dirname -- "$dst")" && pwd)/$target" ;;
  esac
  case "$target" in
    "$CONFIG_SRC"|"$CONFIG_SRC"/*) return 0 ;;
    *) return 1 ;;
  esac
}

link_points_to() {
  local dst="$1" src="$2" target
  [ -L "$dst" ] || return 1
  target="$(readlink -- "$dst")" || return 1
  case "$target" in
    /*) ;;
    *) target="$(cd -P -- "$(dirname -- "$dst")" && pwd)/$target" ;;
  esac
  [ "$target" = "$src" ]
}

new_backup_dir() {
  local ts dir n
  ts="$(date +%Y%m%d-%H%M%S)"
  dir="$BACKUP_ROOT/$ts"
  n=1
  while [ -e "$dir" ]; do
    dir="$BACKUP_ROOT/$ts-$n"
    n=$((n + 1))
  done
  printf '%s' "$dir"
}

# Move an existing path out of the way, preserving its path relative to $HOME.
backup_target() {
  local dst="$1" rel bkp
  rel="${dst#"$HOME"/}"
  bkp="$BACKUP_DIR/$rel"
  do_cmd mkdir -p -- "$(dirname -- "$bkp")"
  do_cmd mv -- "$dst" "$bkp"
  log "backed up: $dst -> $bkp"
}

parse_flags() {
  local cmd="$1"; shift
  RESTORE=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --dry-run) DRY_RUN=1 ;;
      --restore)
        [ "$cmd" = "deinit" ] || { echo "error: --restore is only valid with deinit" >&2; exit 1; }
        RESTORE=1
        ;;
      *) echo "error: unknown option for $cmd: $1" >&2; exit 1 ;;
    esac
    shift
  done
}

init() {
  echo "Initializing dotfiles from $REPO_DIR"
  [ -d "$CONFIG_SRC" ] || { echo "error: $CONFIG_SRC not found" >&2; exit 1; }
  command -v git >/dev/null 2>&1 || warn "git not found in PATH; config will be linked, install git to use it"
  command -v nvim >/dev/null 2>&1 || warn "nvim not found in PATH; config will be linked, install neovim to use it"
  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p -- "$DEST_ROOT"
  fi

  BACKUP_DIR=""
  local m src dst
  for m in "${MAPPINGS[@]}"; do
    src="$(printf '%s/%s' "$REPO_DIR" "${m%%|*}")"
    dst="$(printf '%s/%s' "$DEST_ROOT" "${m##*|}")"

    if [ ! -e "$src" ] && [ ! -L "$src" ]; then
      warn "source missing, skipped: ${src#"$REPO_DIR"/}"
      continue
    fi

    do_cmd mkdir -p -- "$(dirname -- "$dst")"

    if link_points_to "$dst" "$src"; then
      log "ok:       $dst"
      continue
    fi

    if [ -L "$dst" ] && is_managed_link "$dst"; then
      # Stale or wrong-repo link previously created by us: replace directly.
      do_cmd rm -- "$dst"
    elif [ -e "$dst" ] || [ -L "$dst" ]; then
      if [ -z "$BACKUP_DIR" ]; then
        BACKUP_DIR="$(new_backup_dir)"
        do_cmd mkdir -p -- "$BACKUP_DIR"
      fi
      backup_target "$dst"
    fi

    do_cmd ln -s -- "$src" "$dst"
    log "linked:   $dst -> ${src#"$REPO_DIR"/}"
  done

  if [ -n "$BACKUP_DIR" ]; then
    if [ "$DRY_RUN" -eq 0 ]; then
      mkdir -p -- "$BACKUP_ROOT"
      printf '%s\n' "$BACKUP_DIR" > "$LATEST_FILE"
    fi
    echo "Backups saved in $BACKUP_DIR"
  fi

  echo "Done."
}

restore_latest() {
  local backup="$1" m dst rel src_bkp
  [ -d "$backup" ] || { echo "error: backup dir not found: $backup" >&2; exit 1; }
  for m in "${MAPPINGS[@]}"; do
    dst="$(printf '%s/%s' "$DEST_ROOT" "${m##*|}")"
    rel="${dst#"$HOME"/}"
    src_bkp="$backup/$rel"
    if [ ! -e "$src_bkp" ] && [ ! -L "$src_bkp" ]; then
      continue
    fi
    if [ -e "$dst" ] || [ -L "$dst" ]; then
      warn "restore skipped (path exists): $dst"
      continue
    fi
    do_cmd mkdir -p -- "$(dirname -- "$dst")"
    do_cmd mv -- "$src_bkp" "$dst"
    log "restored: $dst"
  done
}

deinit() {
  echo "Deinitializing dotfiles from $REPO_DIR"
  local m dst removed=0
  for m in "${MAPPINGS[@]}"; do
    dst="$(printf '%s/%s' "$DEST_ROOT" "${m##*|}")"
    if is_managed_link "$dst"; then
      do_cmd rm -- "$dst"
      log "unlinked: $dst"
      removed=$((removed + 1))
    elif [ -e "$dst" ] || [ -L "$dst" ]; then
      log "skipped (not managed by this repo): $dst"
    fi
  done

  if [ "$RESTORE" -eq 1 ]; then
    if [ -f "$LATEST_FILE" ]; then
      local backup
      backup="$(cat "$LATEST_FILE")"
      echo "Restoring backup from $backup"
      restore_latest "$backup"
    else
      warn "no backup recorded in $LATEST_FILE"
    fi
  elif [ -f "$LATEST_FILE" ]; then
    echo "Backup available at $(cat "$LATEST_FILE") (use 'deinit --restore' or restore manually)."
  fi

  echo "Done. Removed $removed link(s)."
}

status() {
  local m src dst
  for m in "${MAPPINGS[@]}"; do
    src="$(printf '%s/%s' "$REPO_DIR" "${m%%|*}")"
    dst="$(printf '%s/%s' "$DEST_ROOT" "${m##*|}")"
    if link_points_to "$dst" "$src"; then
      printf '  linked   %s\n' "$dst"
    elif is_managed_link "$dst"; then
      printf '  linked?  %s (points elsewhere in repo: %s)\n' "$dst" "$(readlink -- "$dst")"
    elif [ -L "$dst" ]; then
      printf '  foreign  %s -> %s\n' "$dst" "$(readlink -- "$dst")"
    elif [ -e "$dst" ]; then
      printf '  exists   %s (not a link)\n' "$dst"
    else
      printf '  missing  %s\n' "$dst"
    fi
    [ -e "$src" ] || warn "source missing: ${src#"$REPO_DIR"/}"
  done
}

cmd="${1:-}"
case "$cmd" in
  init|deinit)
    shift
    parse_flags "$cmd" "$@"
    "$cmd"
    ;;
  status)
    shift
    [ "$#" -eq 0 ] || { echo "error: status takes no options" >&2; exit 1; }
    status
    ;;
  -h|--help|help)
    sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'
    ;;
  *)
    echo "Usage: $0 {init [--dry-run]|deinit [--restore] [--dry-run]|status}" >&2
    exit 1
    ;;
esac
