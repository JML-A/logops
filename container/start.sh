#!/bin/sh
set -eu
case "${HTTP_PORT:-}" in ''|*[!0-9]*) echo 'invalid HTTP_PORT' >&2; exit 1;; esac
[ "$HTTP_PORT" -ge 1024 ] && [ "$HTTP_PORT" -le 65535 ] || exit 1
# Expand only HTTP_PORT; preserve Nginx variables such as $uri.
# shellcheck disable=SC2016
envsubst '${HTTP_PORT}' < /etc/logops/nginx.conf.template > /tmp/nginx.conf
exec nginx -c /tmp/nginx.conf -g 'daemon off;'
