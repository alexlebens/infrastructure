#!/bin/sh
set -u

ONCE=0
FORCE=0
for arg in "$@"; do
  case "$arg" in
    --once) ONCE=1 ;;
    --force) FORCE=1 ;;
    *)
      printf 'Usage: %s [--once] [--force]\n' "$0" >&2
      exit 1
      ;;
  esac
done

log() { printf '%s [sync] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

wait_ready() {
  log "Waiting for APP_KEY..."
  until grep -q '^base64:' /app/storage/app.key 2>/dev/null; do sleep 2; done
  IFS= read -r APP_KEY < /app/storage/app.key
  export APP_KEY

  log "Waiting for database migrations..."
  until php artisan migrate:status 2>/dev/null | grep -vq "Pending"; do sleep 5; done
}

pending_jobs() {
  php -r '
    require "/app/vendor/autoload.php";
    $app = require "/app/bootstrap/app.php";
    $app->make(\Illuminate\Contracts\Console\Kernel::class)->bootstrap();
    $q = \Illuminate\Support\Facades\Queue::connection("redis");
    echo $q->size("high") + $q->size("default") + $q->size("low");
  ' 2>/dev/null
}

seconds_until_next() {
  php -r '
    $day = getenv("SYNC_DAY") ?: "Sunday";
    $time = getenv("SYNC_TIME") ?: "04:00";
    $now = time();
    if ($day === "*" || strcasecmp($day, "daily") === 0) {
      $today = strtotime("today $time", $now);
      $next = ($today > $now) ? $today : strtotime("tomorrow $time", $now);
    } else {
      $today = strtotime("today $time", $now);
      $next = (date("N", $now) == date("N", strtotime($day)) && $today > $now)
        ? $today
        : strtotime("next $day $time", $now);
    }
    echo max(60, $next - $now);
  '
}

run_sync() {
  if [ "$FORCE" -ne 1 ]; then
    pending=$(pending_jobs)
    if [ -z "$pending" ] || [ "$pending" -ne 0 ] 2>/dev/null; then
      log "Skipping lychee:sync (pending queue size: ${pending:-unknown})"
      return 0
    fi
  fi

  set --
  for root in /mnt/Artists /mnt/Museums /mnt/Pictures; do
    for dir in "$root"/*; do
      [ -d "$dir" ] || continue
      case "$(basename "$dir")" in @eaDir) continue ;; esac
      set -- "$@" "$dir"
    done
  done

  if [ "$#" -gt 0 ]; then
    log "Starting lychee:sync for $# directories"
    if LOG_CHANNEL=stderr php artisan lychee:sync "$@" --import_via_symlink=1 --skip_duplicates=1; then
      log "lychee:sync completed successfully"
    else
      log "lychee:sync exited with status $?"
    fi
  else
    log "No directories found to sync"
  fi
}

wait_ready

if [ "$ONCE" -eq 1 ]; then
  run_sync
  exit 0
fi

log "Sync scheduler ready (SYNC_DAY=${SYNC_DAY:-Sunday}, SYNC_TIME=${SYNC_TIME:-04:00})"
while true; do
  secs=$(seconds_until_next)
  log "Sleeping ${secs}s until next sync"
  sleep "$secs"
  run_sync
done
