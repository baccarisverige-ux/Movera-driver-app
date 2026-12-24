#!/usr/bin/env bash
# The phone run's ride on this computer, no phone: the real app
# (integration_test/local_ride_test.dart) against a movera-server started
# here, with a database of its own. Nothing outside this computer is used.
#
#   tool/local_ride.sh <en|sv|fr> <390|320> <live|ends|booked|cold|radar> [names of ends]
#
# cold: the app is killed at every stage and started again, one process for
# each stage (integration_test/staging/trip_cold.dart).
#
# booked: a ride for later: offer, list, details, cancel reasons, Leave now.
#
# Needs: MOVERA_SERVER_DIR (movera-server, `npm ci` done), PGHOST PGPORT
# PGUSER of a local PostgreSQL 16, MOVERA_TL_PHONE and MOVERA_TL_RIDER_PHONE
# (movera-server's own test driver and rider: src/drivers/seedTest.ts).
# LOCAL_RIDE_PHONE: iphone (its own touch wrapper, safe areas 59 / 34) or
# android.
# LOCAL_RIDE_LINE: a slow line, ms (`150,profile=600`). LOCAL_RIDE_STAGES:
# these stages of cold / radar only, with blanks.
# LOCAL_RIDE_PORT: the server's port (8101); another port = another run
# beside this one. LOCAL_RIDE_OUT: pictures and log.
set -euo pipefail
cd "$(dirname "$0")/.."
language=$1 width=$2 scenario=$3 only=${4:-}
: "${MOVERA_SERVER_DIR:?}" "${PGHOST:?}" "${PGPORT:?}" "${PGUSER:?}"
: "${MOVERA_TL_PHONE:?}" "${MOVERA_TL_RIDER_PHONE:?}"
case $PGHOST in 127.0.0.1 | localhost | /*) ;; *)
  echo "PGHOST must be this computer" >&2
  exit 2
  ;;
esac
port=${LOCAL_RIDE_PORT:-8101}
db=local_ride_$port
base=http://127.0.0.1:$port
out=$(realpath -m "${LOCAL_RIDE_OUT:-build/local_ride}/$language-$width-$scenario-$port")
rm -rf "$out"
mkdir -p "$out"

dropdb --if-exists "$db" 2>/dev/null
createdb "$db"
in_server() {
  (cd "$MOVERA_SERVER_DIR" && exec env -i PATH="$PATH" HOME="$HOME" \
    MOVERA_ENV=development PORT="$port" HOST=127.0.0.1 LOG_LEVEL=info \
    DATABASE_URL="postgres://$PGUSER@$PGHOST:$PGPORT/$db" \
    SEED_TEST_ON_START=true node --import tsx "$@")
}
in_server src/main.ts >"$out/server.txt" 2>&1 &
server=$!
trap 'pkill -P $server 2>/dev/null; kill $server 2>/dev/null || true' EXIT
for _ in $(seq 90); do
  curl -sf -m 2 "$base/healthz" >/dev/null && break
  sleep 1
done

# The driver's language; the long-stop question after 2 min, not 15.
psql -q -d "$db" -c "update drivers set language='$language'" \
  -c "update config_live set document=jsonb_set(document,'{rideCheck,stopMinutes}','2') where doc='driver_app_config'"

# An admin of this throwaway database, for the rides Movera cancels.
random() { od -An -N16 -tx1 /dev/urandom | tr -d ' \n'; }
json() { node -pe "JSON.parse(require('fs').readFileSync(0))['$1'] ?? ''"; }
call() { curl -s -X POST "$base/api/v1/admin/auth/$1" -H 'X-Api-Version: 0.5' \
  -H 'Content-Type: application/json' -H "Idempotency-Key: $(random)" -d "$2"; }
secret="Local-$(random)"
link=$(in_server src/admin/cli.ts create --email local@movera.test --name Local --role super)
setup=$(grep -oE 'token=[A-Za-z0-9_-]+' <<<"$link" | head -1 | cut -d= -f2)
call setup-password "{\"setupToken\":\"$setup\",\"password\":\"$secret\"}" >/dev/null
admin=$(call sign-in "{\"email\":\"local@movera.test\",\"password\":\"$secret\"}" | json accessToken)

# One process of the app, with its picture folder and what to run.
app() {
  mkdir -p "$1"
  env MOVERA_TL_CODE=1234 MOVERA_TL_OUT="$1" MOVERA_TL_MOCK_FILE="$out/pos" \
    MOVERA_LOCAL_LANGUAGE="$language" MOVERA_LOCAL_WIDTH="$width" \
    MOVERA_LOCAL_SCENARIO="$scenario" MOVERA_LOCAL_ONLY="$2" \
    MOVERA_LOCAL_ADMIN="$admin" MOVERA_LOCAL_MEMORY="$out/phone" \
    MOVERA_LOCAL_LINE="${LOCAL_RIDE_LINE:-}" \
    MOVERA_LOCAL_PHONE="${LOCAL_RIDE_PHONE:-iphone}" \
    TZ=Europe/Stockholm timeout 3000 flutter test --no-pub integration_test/local_ride_test.dart \
    -d flutter-tester --dart-define=MOVERA_AUTH_REQUIRED=true \
    --dart-define=MOVERA_API_BASE_URL="$base" 2>&1 | tee "$1/log.txt"
}
stages=stages
if [ "$scenario" = radar ]; then
  stages=radarStages scenario=cold
fi
if [ "$scenario" != cold ]; then
  app "$out" "$only"
  exit
fi
red=0 number=0
for stage in ${LOCAL_RIDE_STAGES:-$(sed -n \
  "/ $stages = \[/,/\];/s/^ *'\(.*\)',$/\1/p" \
  integration_test/staging/trip_cold.dart)}; do
  number=$((number + 1))
  # The app kills itself, so the test tool always says "failed": what
  # counts is the log's FAIL lines, and that the stage came to its end.
  dir="$out/$(printf %02d $number)-$stage"
  app "$dir" "$stage" >/dev/null || true
  grep -q "MOVERA-TL KILLED" "$dir/log.txt" || {
    echo "$stage: did not reach its end"
    red=1
  }
  grep -E "CHECK .* FAIL" "$dir/log.txt" | sed "s/^/$stage: /" && red=1
done
exit $red
