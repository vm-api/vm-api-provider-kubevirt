#!/usr/bin/env bash
# Warm-pool idle-timeout e2e (vm-api spec 004 US5): a claim whose consumer
# stops renewing its Lease is suspended about idle.timeout later; renewing
# alone does not resume it; setting Running does, and restarts the timer.
# Run after `kubectl apply -f pool.yaml` once the pool is ready.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
export KUBECONFIG="${KUBECONFIG:-$root/.e2e/kubeconfig}"
ns=team-a
claim=agent-idle
get() { kubectl -n "$ns" get vmclaim "$claim" -o jsonpath="$1"; }

kubectl -n "$ns" apply -f - >/dev/null <<YAML
apiVersion: vm-api.io/v1alpha1
kind: VirtualMachineClaim
metadata:
  name: $claim
  namespace: $ns
spec:
  poolRef:
    name: agents
  idle:
    timeout: 30s
YAML
until [[ "$(get '{.status.phase}')" == Running ]]; do sleep 0.5; done
renewed=$(kubectl -n "$ns" get lease "$claim-activity" -o jsonpath='{.spec.renewTime}')
echo "Running; lease renewTime $renewed; not renewing from now on"
t0=$(date +%s)
until [[ "$(get '{.spec.operatingMode}')" == Suspended ]]; do sleep 0.5; done
echo "operatingMode became Suspended $(( $(date +%s) - t0 ))s later"
until [[ "$(get '{.status.phase}')" == Suspended ]]; do sleep 0.5; done
vm=$(get '{.status.virtualMachineName}')
echo "claim Suspended/$(get '{.status.conditions[?(@.type=="Suspended")].reason}');" \
  "VMI Paused=$(kubectl -n "$ns" get vmi "$vm" -o jsonpath='{.status.conditions[?(@.type=="Paused")].status}')"

kubectl -n "$ns" patch lease "$claim-activity" --type=merge \
  -p "{\"spec\":{\"renewTime\":\"$(date -u +%Y-%m-%dT%H:%M:%S.000000Z)\"}}" >/dev/null
sleep 5
echo "after a renewal alone: phase $(get '{.status.phase}') (want Suspended)"

kubectl -n "$ns" patch vmclaim "$claim" --type=merge -p '{"spec":{"operatingMode":"Running"}}' >/dev/null
until [[ "$(get '{.status.phase}')" == Running ]]; do sleep 0.5; done
echo "resumed; lease renewTime now $(kubectl -n "$ns" get lease "$claim-activity" -o jsonpath='{.spec.renewTime}') (bumped on resume)"
kubectl -n "$ns" delete vmclaim "$claim" --wait=false >/dev/null
