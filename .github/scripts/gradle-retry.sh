#!/usr/bin/env bash
# Runs ./gradlew with the given arguments and retries it only when it failed
# to download a dependency: the Gradle plugin portal timing out on a settings
# plugin, Maven Central answering 429 Too Many Requests, a dropped connection.
# A registry outage can last a few minutes, so the waits grow (30 s, 90 s,
# 180 s). Any other failure (a compile error, a lint finding, a failing test)
# is returned at once with Gradle's own exit status.
set -uo pipefail

DOWNLOAD_FAILURE='could not resolve plugin artifact|Could not GET|Could not HEAD|Could not download|Received status code 429|Too Many Requests|Read timed out|Connect timed out|connect timed out|Connection reset|Remote host terminated the handshake'
WAITS=(30 90 180)

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

attempt=1
while :; do
  ./gradlew "$@" 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  [ "$status" -eq 0 ] && exit 0
  if [ "$attempt" -le "${#WAITS[@]}" ] && grep -qE "$DOWNLOAD_FAILURE" "$log"; then
    wait_s=${WAITS[$((attempt - 1))]}
    echo "::warning::gradlew $* failed downloading a dependency (attempt $attempt of $(( ${#WAITS[@]} + 1 ))); retrying in ${wait_s}s"
    sleep "$wait_s"
    attempt=$((attempt + 1))
    continue
  fi
  exit "$status"
done
