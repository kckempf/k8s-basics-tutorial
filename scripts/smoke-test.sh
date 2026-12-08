#!/usr/bin/env bash
# Runs every step of the tutorial against a throwaway Minikube profile and checks
# the result each README promises. For maintainers: run it after changing a step.
#
#   scripts/smoke-test.sh            # create profile, test, delete profile
#   KEEP=1 scripts/smoke-test.sh     # leave the profile running afterwards
#
# It only ever talks to the context named $PROFILE, never your current context.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PROFILE=${PROFILE:-k8s-basics-smoke}
k() { kubectl --context "$PROFILE" "$@"; }

pass() { printf '  \033[32mok\033[0m   %s\n' "$1"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$1"; exit 1; }
step() { printf '\n== %s\n' "$1"; }

# wait_for <seconds> <description> <command...>: retry until the command succeeds.
wait_for() {
  local timeout=$1 what=$2; shift 2
  local deadline=$((SECONDS + timeout))
  local out
  until out=$("$@" 2>&1); do
    if ((SECONDS >= deadline)); then
      printf '%s\n' "${out:-(no output)}" | tail -5 | sed 's/^/       /'
      fail "$what (timed out after ${timeout}s)"
    fi
    sleep 3
  done
  pass "$what"
}

# in_cluster <command>: run a shell command in a short-lived busybox pod.
in_cluster() {
  k run "smoke-client-$RANDOM" --rm -i --quiet --restart=Never \
    --image=busybox:1.37 --command -- sh -c "$1"
}

step "Layout"
for f in README.md scripts/check-prereqs.sh \
  01-pods/README.md 01-pods/pod.yaml \
  02-deployments/README.md 02-deployments/deployment.yaml \
  03-labels/README.md \
  04-services/README.md 04-services/service.yaml \
  05-ingress/README.md 05-ingress/ingressroute.yaml \
  06-hpa/README.md 06-hpa/cpu-burner.yaml 06-hpa/hpa.yaml 06-hpa/load-generator.yaml; do
  [[ -f "$ROOT/$f" ]] || fail "missing $f"
done
pass "every step has its README and manifests"

command -v minikube >/dev/null || fail "minikube is not installed"
command -v helm >/dev/null || fail "helm is not installed"

step "Cluster ($PROFILE)"
minikube start -p "$PROFILE" --keep-context --wait=all >/dev/null
[[ -n ${KEEP:-} ]] || trap 'minikube delete -p "$PROFILE" >/dev/null 2>&1' EXIT
pass "minikube profile $PROFILE is up"

step "01 Pods"
k apply -f "$ROOT/01-pods/pod.yaml" >/dev/null
k wait --for=condition=Ready pod/hello --timeout=120s >/dev/null
pass "pod/hello is Ready"
[[ $(k exec hello -- wget -qO- localhost:8080) == *"Hello from hello"* ]] ||
  fail "pod/hello serves its greeting"
pass "pod/hello serves its greeting"
k delete pod hello --wait=true >/dev/null
sleep 3
k get pod hello >/dev/null 2>&1 && fail "a bare pod stays deleted"
pass "a bare pod stays deleted"

step "02 Deployments"
k apply -f "$ROOT/02-deployments/deployment.yaml" >/dev/null
k rollout status deployment/web --timeout=120s >/dev/null
[[ $(k get deployment web -o jsonpath='{.status.readyReplicas}') == 3 ]] ||
  fail "deployment/web has 3 ready replicas"
pass "deployment/web has 3 ready replicas"
victim=$(k get pods -l app=web -o jsonpath='{.items[0].metadata.name}')
k delete pod "$victim" --wait=false >/dev/null
ready_without_victim() {
  [[ $(k get deployment web -o jsonpath='{.status.readyReplicas}') == 3 ]] &&
    ! k get pods -l app=web -o name | grep -q "pod/$victim$"
}
wait_for 120 "a deleted pod is replaced" ready_without_victim
k set env deployment/web VERSION=v2 >/dev/null
k rollout status deployment/web --timeout=120s >/dev/null
[[ $(k exec deploy/web -- wget -qO- localhost:8080) == *"version v2"* ]] ||
  fail "a rolling update serves v2"
pass "a rolling update serves v2"
k rollout undo deployment/web >/dev/null
k rollout status deployment/web --timeout=120s >/dev/null
[[ $(k exec deploy/web -- wget -qO- localhost:8080) == *"version v1"* ]] ||
  fail "rollout undo serves v1 again"
pass "rollout undo serves v1 again"

step "03 Labels"
only_three_pods() { [[ $(k get pods -l app=web -o name | wc -l | tr -d ' ') == 3 ]]; }
wait_for 120 "old pods from the rollback have terminated" only_three_pods
orphan=$(k get pods -l app=web -o jsonpath='{.items[0].metadata.name}')
k label pod "$orphan" app=debug --overwrite >/dev/null
orphan_replaced() {
  [[ $(k get pods -l app=web --field-selector=status.phase=Running -o name | wc -l | tr -d ' ') == 3 ]] &&
    k get pod "$orphan" >/dev/null
}
wait_for 120 "relabelled pod is replaced and left running" orphan_replaced
k delete pod "$orphan" --wait=false >/dev/null

step "04 Services"
k apply -f "$ROOT/04-services/service.yaml" >/dev/null
ready_endpoints() {
  k get endpointslices -l kubernetes.io/service-name=web \
    -o jsonpath='{range .items[*].endpoints[*]}{.conditions.ready}{"\n"}{end}' | grep -c true
}
endpoints_are() { [[ $(ready_endpoints) == "$1" ]]; }
wait_for 60 "service/web has 3 ready endpoints" endpoints_are 3
hosts=$(in_cluster 'for i in $(seq 12); do wget -qO- http://web; done' | sort -u | wc -l | tr -d ' ')
((hosts >= 2)) || fail "service/web spreads requests across pods (saw $hosts)"
pass "service/web spreads requests across pods ($hosts distinct)"
unready=$(k get pods -l app=web -o jsonpath='{.items[0].metadata.name}')
k exec "$unready" -- rm /www/ready
wait_for 60 "an unready pod leaves the endpoints" endpoints_are 2
k exec "$unready" -- touch /www/ready
wait_for 60 "it rejoins once ready" endpoints_are 3

step "05 Ingress"
if k apply -f "$ROOT/05-ingress/ingressroute.yaml" >/dev/null 2>&1; then
  fail "without Traefik the IngressRoute kind is unknown"
fi
pass "without Traefik the IngressRoute kind is unknown"
helm repo add traefik https://traefik.github.io/charts --force-update >/dev/null
helm install traefik traefik/traefik --version 42.1.2 \
  --namespace traefik --create-namespace --kube-context "$PROFILE" --wait >/dev/null
pass "traefik chart is installed"
k apply -f "$ROOT/05-ingress/ingressroute.yaml" >/dev/null
pass "the IngressRoute is accepted once Traefik is installed"
routes() {
  local out
  out=$(in_cluster "wget -qO- --header 'Host: web.local' http://traefik.traefik")
  [[ $out == *"Hello from web-"* ]]
}
wait_for 60 "Host: web.local routes to service/web" routes
no_route() {
  local out
  out=$(in_cluster "wget -qO- http://traefik.traefik 2>&1; true")
  [[ $out == *"404"* ]]
}
wait_for 30 "a request with no matching host gets 404" no_route

step "06 HPA"
minikube addons enable metrics-server -p "$PROFILE" >/dev/null
k apply -f "$ROOT/06-hpa/cpu-burner.yaml" -f "$ROOT/06-hpa/hpa.yaml" >/dev/null
k rollout status deployment/cpu-burner --timeout=120s >/dev/null
burn_ok() {
  local out ip
  ip=$(k get pods -l app=cpu-burner -o jsonpath='{.items[0].status.podIP}')
  # On failure, also call the Pod directly, to tell a Service problem from a Pod problem.
  out=$(in_cluster "wget -T 5 -qO- http://cpu-burner/cgi-bin/burn ||
    { echo \"via Pod IP $ip:\"; wget -T 5 -qO- http://$ip:8080/cgi-bin/burn; echo \"exit \$?\"; }" 2>&1)
  [[ $out == "burned some CPU"* ]] || { printf '%s\n' "$out"; return 1; }
}
wait_for 60 "cpu-burner answers /cgi-bin/burn" burn_ok
has_metric() { [[ -n $(k get hpa cpu-burner -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}') ]]; }
wait_for 240 "the HPA reads a CPU metric" has_metric
k apply -f "$ROOT/06-hpa/load-generator.yaml" >/dev/null
scaled_up() { (($(k get hpa cpu-burner -o jsonpath='{.status.desiredReplicas}') > 1)); }
wait_for 300 "load scales cpu-burner above 1 replica" scaled_up
k delete -f "$ROOT/06-hpa/load-generator.yaml" --wait=false >/dev/null

printf '\nAll steps passed.\n'
