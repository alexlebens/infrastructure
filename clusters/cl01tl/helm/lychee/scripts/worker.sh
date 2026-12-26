#!/bin/sh
set -u

until grep -q '^base64:' /app/storage/app.key 2>/dev/null; do sleep 2; done
IFS= read -r APP_KEY < /app/storage/app.key
export APP_KEY

until php artisan migrate:status 2>/dev/null | grep -vq "Pending"; do sleep 5; done

pids=""
for _ in 1 2; do
  php artisan queue:work --queue=high,default,low --tries=3 --timeout=3600 --sleep=3 --max-time=3600 &
  pids="$pids $!"
done
# shellcheck disable=SC2086
trap 'kill $pids 2>/dev/null' TERM INT
wait
