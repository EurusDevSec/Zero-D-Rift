#!/usr/bin/env bash
# metrics_stack_check.sh — SPEC-P7 scenario 1 on EKS (read only): the metrics stack
# has no persistent volume, no AWS identity, only approved workloads, images by digest.
#
#   metrics_stack_check.sh --context zdr-eks
#
# Run in a window after both apps are Healthy, before teardown. Only `kubectl get`.
# Never prints the kube context, node names or IPs. Exit 0 PASS, 1 FAIL, 2 read error.
set -euo pipefail
die() { echo "metrics_stack_check: $*" >&2; exit 2; }
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CTX=""
while (( $# )); do
  case "$1" in
    --context) CTX="$2"; shift 2 ;;
    -h|--help) sed -n 2,8p "$0"; exit 0 ;;
    *) die "unknown argument $1" ;;
  esac
done
[[ -n "$CTX" ]] || die "need --context"
pyp() { if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
for ns in prometheus-system opencost; do
  timeout 60 kubectl --context "$CTX" -n "$ns" get pvc,serviceaccounts,pods,replicasets,deployments,statefulsets,daemonsets \
    -o json </dev/null > "$T/$ns.json" || die "READ_FAILED kubectl get in $ns"
done
python -I "$(pyp "$HERE/metrics_stack_check.py")" "$(pyp "$T/prometheus-system.json")" "$(pyp "$T/opencost.json")"
