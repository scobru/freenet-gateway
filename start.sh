#!/bin/bash
# Run Caddy and the Freenet node; if either exits, the container stops and CapRover restarts it.
: "${FREENET_ALLOWED_HOST:?set FREENET_ALLOWED_HOST to the public domain of this app, e.g. try.example.com}"

# update now, so the node does not restart ~20 s after boot; bounded and non-fatal (exit 2 = already up to date)
timeout 300 freenet update; code=$?
[ "$code" -eq 0 ] || [ "$code" -eq 2 ] || echo "freenet update: exit $code, starting the installed version"

node() {
  while true; do
    # the node's per-callsite rate-limit notices are ~10 lines/30 s of noise; process substitution keeps freenet's own exit code in $?
    freenet > >(grep --line-buffered -v 'RATE LIMIT per-callsite') 2>&1
    code=$?
    if [ "$code" -eq 42 ]; then # a new version is out
      echo "freenet update detected (exit 42), running freenet update..."
      freenet update || [ $? -eq 2 ] || return 1 # 2 = already up to date
      continue
    fi
    return "$code"
  done
}

caddy run --config /etc/caddy/Caddyfile &
node &
wait -n
exit $?
