#!/bin/sh
set -e

if ! id -u geocoding-api >/dev/null 2>&1; then
    useradd --system --user-group --home-dir /var/lib/geocoding-api --no-create-home geocoding-api
fi
mkdir -p /var/lib/geocoding-api
