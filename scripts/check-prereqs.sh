#!/usr/bin/env bash
# Run this before the session. It checks your tools, starts Minikube and
# pre-pulls the images the tutorial uses, so nothing downloads during the talk.
set -uo pipefail

ok=1
check() {
  if eval "$2" >/dev/null 2>&1; then printf '  \033[32mok\033[0m   %s\n' "$1"
  else printf '  \033[31mFAIL\033[0m %s\n       fix: %s\n' "$1" "$3"; ok=0; fi
}

echo "Checking tools"
check "docker is installed and running" "docker info" \
  "install Docker Desktop or OrbStack and start it"
check "minikube is installed" "command -v minikube" "brew install minikube"
check "kubectl is installed" "command -v kubectl" "brew install kubectl"
check "helm is installed" "command -v helm" "brew install helm"
((ok)) || { echo; echo "Fix the items above, then run this script again."; exit 1; }

echo
echo "Starting Minikube (the first start downloads about 1 GB)"
minikube status >/dev/null 2>&1 || minikube start --driver=docker || {
  echo "minikube start failed. Try: minikube delete && minikube start --driver=docker"; exit 1; }
check "cluster answers on the minikube context" "kubectl --context minikube get nodes" \
  "minikube delete && minikube start --driver=docker"

echo
echo "Pre-pulling images"
for image in busybox:1.37 traefik:v3.7.16; do
  minikube image pull "$image" >/dev/null && echo "  ok   $image"
done
helm repo add traefik https://traefik.github.io/charts --force-update >/dev/null &&
  echo "  ok   traefik Helm chart repo"

echo
current=$(kubectl config current-context 2>/dev/null)
if [[ $current == minikube ]]; then
  echo "Ready. kubectl points at minikube."
else
  echo "Ready, but kubectl currently points at: $current"
  echo "Switch before you start, so the exercises never touch a real cluster:"
  echo "  kubectl config use-context minikube"
fi
