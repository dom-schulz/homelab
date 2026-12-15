#!/bin/sh
# Run by the nginx entrypoint before nginx starts: hash PUSH_PASSWORD into the
# htpasswd file, so no password file is kept on disk outside the container.
set -eu
: "${PUSH_USER:?}" "${PUSH_PASSWORD:?}"
umask 027
printf '%s:%s\n' "$PUSH_USER" "$(printf '%s' "$PUSH_PASSWORD" | mkpasswd -m sha512)" > /etc/nginx/htpasswd
chgrp nginx /etc/nginx/htpasswd
