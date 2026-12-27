#!/usr/bin/env bash
# Build the image, copy it straight into the k3s server's image store over SSH
# (no registry), and deploy.
#
#   DEPLOY_HOST=user@server scripts/k8s-remote.sh
#
# DEPLOY_HOST  SSH login on the k3s server; needs passwordless sudo for k3s.
# BUILD_HOST   optional SSH login of a machine with Docker to build on, for
#              when this one has none. Builds the committed HEAD there.
# OVERLAY      what to apply. Default k8s/overlays/remote (with the ingress);
#              k8s/base deploys without one, e.g. before DNS points here.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${DEPLOY_HOST:?Set DEPLOY_HOST to the SSH login of the k3s server, e.g. user@server}"
OVERLAY=${OVERLAY:-k8s/overlays/remote}
TAG=${TAG:-$(date -u +%Y%m%d%H%M%S)-$(git rev-parse --short HEAD)}
IMAGE=briege-cv:$TAG

if [ -n "${BUILD_HOST:-}" ]; then
  git diff --quiet HEAD -- . || echo "Note: uncommitted changes are not in the build (BUILD_HOST builds HEAD)." >&2
  git archive HEAD | ssh "$BUILD_HOST" "docker build -q --platform ${PLATFORM:-linux/amd64} -t $IMAGE -"
  ssh "$BUILD_HOST" "docker save $IMAGE" | ssh "$DEPLOY_HOST" "sudo k3s ctr images import -"
  ssh "$BUILD_HOST" "docker rmi $IMAGE" >/dev/null
else
  docker build --platform "${PLATFORM:-linux/amd64}" -t "$IMAGE" .
  docker save "$IMAGE" | ssh "$DEPLOY_HOST" "sudo k3s ctr images import -"
fi

# Render on the server (kubectl lives there) with this build's tag, without
# editing the committed manifests.
tar -c k8s | ssh "$DEPLOY_HOST" "
  set -euo pipefail
  d=\$(mktemp -d); trap 'rm -rf \"\$d\"' EXIT
  tar -x -C \"\$d\"
  sudo k3s kubectl kustomize \"\$d/$OVERLAY\" \
    | sed 's#image: briege-cv:latest#image: $IMAGE#' \
    | sudo k3s kubectl apply -f -
  sudo k3s kubectl -n briege-cv rollout status deployment/briege-cv --timeout=120s
"

echo "Deployed $IMAGE ($OVERLAY)"
