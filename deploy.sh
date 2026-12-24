#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:?Usage: bash deploy.sh <version>}"
PREFIX="kolgushkin-01"
REGISTRY_PORT="6001"
APP_PORT="8003"
IMAGE="localhost:${REGISTRY_PORT}/${PREFIX}/probe:${VERSION}"

if [ "$(docker info --format '{{.Swarm.LocalNodeState}}')" != "active" ]; then
  docker swarm init --advertise-addr eth0
fi

if ! docker ps -a --format '{{.Names}}' | grep -qx "${PREFIX}-registry"; then
  docker run -d --name "${PREFIX}-registry" \
    --restart unless-stopped \
    -p "${REGISTRY_PORT}:5000" \
    -v "${PREFIX}-registry:/var/lib/registry" \
    registry:2
fi

SECONDS=0
until curl -sf "http://127.0.0.1:${REGISTRY_PORT}/v2/" > /dev/null || [ $SECONDS -ge 60 ]; do sleep 1; done

docker build --build-arg VERSION="${VERSION}" -t "${IMAGE}" .
docker push "${IMAGE}"

VERSION="${VERSION}" docker stack deploy --detach=false -c stack.yaml "${PREFIX}"

SECONDS=0
until curl -sf -m 3 "http://127.0.0.1:${APP_PORT}/notes" > /dev/null || [ $SECONDS -ge 90 ]; do sleep 2; done
curl -s "http://127.0.0.1:${APP_PORT}/notes"
echo
