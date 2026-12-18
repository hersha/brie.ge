#!/usr/bin/env bash
# Build for the server's CPU, push to the registry, and deploy to the k3s cluster.
#   IMAGE=ghcr.io/<you>/briege-cv KUBE_CONTEXT=<context> scripts/k8s-remote.sh
set -euo pipefail
cd "$(dirname "$0")/.."

: "${IMAGE:?Set IMAGE, e.g. ghcr.io/<you>/briege-cv}"
: "${KUBE_CONTEXT:?Set KUBE_CONTEXT to your k3s kubeconfig context}"
PLATFORM=${PLATFORM:-linux/amd64}
TAG=${TAG:-$(date +%Y%m%d%H%M%S)}
OVERLAY=k8s/overlays/remote

docker buildx build --platform "$PLATFORM" -t "$IMAGE:$TAG" --push .

# Render with the pushed tag without editing the committed kustomization.
kubectl kustomize "$OVERLAY" \
  | sed "s#ghcr.io/OWNER/briege-cv:latest#$IMAGE:$TAG#" \
  | kubectl --context "$KUBE_CONTEXT" apply -f -
kubectl --context "$KUBE_CONTEXT" -n briege-cv rollout status deployment/briege-cv --timeout=120s

echo "Deployed $IMAGE:$TAG"
