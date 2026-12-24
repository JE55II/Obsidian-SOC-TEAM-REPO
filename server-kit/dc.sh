#!/bin/bash
# docker compose for the Team Relay stack, from any folder. Example: ./dc.sh ps
. "$(dirname "$0")/common.sh"
dc "$@"
