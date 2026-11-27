#!/bin/sh
set -e
CFG="kas-syskey.yml:kas/machine/amd64-iso.yml:kas/opt/firmware.yml"
[ "$1" = "test" ] && CFG="$CFG:kas/test-access.yml"
./kas-container build "$CFG"

