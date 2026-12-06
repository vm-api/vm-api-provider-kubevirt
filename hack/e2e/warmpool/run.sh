#!/usr/bin/env bash
# Warm-pool e2e on the kind cluster (vm-api spec 004 T063): claim a suspended
# member, suspend and resume it through operatingMode, and time each step.
# Run after `kubectl apply -f pool.yaml` once the pool reports 1/1 suspended.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$root/.e2e/kubeconfig}"
ns=team-a
claim="${1:-agent-1}"

ms() { python3 -c 'import time; print(int(time.time()*1000))'; }
phase() { kubectl -n "$ns" get vmclaim "$claim" -o jsonpath='{.status.phase}' 2>/dev/null || true; }
wait_phase() {
  local want=$1 t0=$2
  for _ in $(seq 1 1200); do
    [[ "$(phase)" == "$want" ]] && { echo "$(( $(ms) - t0 )) ms"; return; }
    sleep 0.05
  done
  echo "timed out waiting for phase $want (now $(phase))" >&2; exit 1
}
mode() {
  kubectl -n "$ns" patch vmclaim "$claim" --type=merge -p "{\"spec\":{\"operatingMode\":\"$1\"}}" >/dev/null
}

t0=$(ms)
kubectl -n "$ns" apply -f - >/dev/null <<YAML
apiVersion: vm-api.io/v1alpha1
kind: VirtualMachineClaim
metadata:
  name: $claim
  namespace: $ns
spec:
  poolRef:
    name: agents
YAML
printf 'bind + resume to Running: '; wait_phase Running "$t0"
vm=$(kubectl -n "$ns" get vmclaim "$claim" -o jsonpath='{.status.virtualMachineName}')
echo "bound to $vm ($(kubectl -n "$ns" get vmclaim "$claim" -o jsonpath='{.status.conditions[?(@.type=="Bound")].reason}'))," \
  "address $(kubectl -n "$ns" get vmclaim "$claim" -o jsonpath='{.status.addresses[0].address}')"

for i in 1 2 3; do
  t0=$(ms); mode Suspended; printf 'suspend %d: ' "$i"; wait_phase Suspended "$t0"
  t0=$(ms); mode Running;   printf 'resume  %d: ' "$i"; wait_phase Running "$t0"
done
