"""SPEC-P7 scenario 1 on a live cluster: the metrics stack is pinned and bounded.

Reads `kubectl get pvc,serviceaccounts,pods,replicasets,deployments,statefulsets,daemonsets -o json` of the
namespaces prometheus-system and opencost (one file each, made by metrics_stack_check.sh) and checks:
  M1 no PersistentVolumeClaim                         (no persistent volume, SPEC-P7 D1)
  M2 no ServiceAccount with an IRSA role annotation   (no AWS identity, D3)
  M3 no Pod with AWS credential variables (IRSA or Pod Identity injection)  (D3)
  M4 only approved workloads: no Alertmanager, no Pushgateway, nothing outside the D1/D2 list,
     and every Pod owned by one of them through the real controller chain, matched by namespace, kind,
     name and UID: Pod -> ReplicaSet -> Deployment, or Pod -> StatefulSet/DaemonSet (no standalone Pod,
     no Job, no standalone ReplicaSet with a look-alike name)
  M5 every container and init container image pinned by digest
  M6 every Pod Running or Succeeded
Prints one PASS/FAIL line per check; exit 0 when all pass, 1 when one fails, 2 on unreadable input.
Prints no names of nodes, no IPs and no account values.

CLI: python -I metrics_stack_check.py NS_JSON [NS_JSON ...]
"""
import json
import re
import sys

ALLOWED = re.compile(r"^(prometheus-server|prometheus-kube-state-metrics|prometheus-prometheus-node-exporter|opencost)$")
FORBIDDEN = re.compile(r"alertmanager|pushgateway|grafana|loki|kubecost|dcgm", re.I)
AWS_ENV = {"AWS_ROLE_ARN", "AWS_WEB_IDENTITY_TOKEN_FILE", "AWS_CONTAINER_CREDENTIALS_FULL_URI",
           "AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE", "AWS_ACCESS_KEY_ID"}


def meta(o):
    return (o or {}).get("metadata", {}) or {}


def approved(name):
    return bool(ALLOWED.match(name)) and not FORBIDDEN.search(name)


def parent(o, index):
    """The object the controller reference of `o` points to, if it exists in the same namespace with
    that kind, name and UID; else None."""
    refs = [r for r in meta(o).get("ownerReferences") or [] if r.get("controller") is True]
    if len(refs) != 1:
        return None
    r = refs[0]
    p = index.get((meta(o).get("namespace", ""), r.get("kind"), r.get("uid")))
    return p if p is not None and meta(p).get("name") == r.get("name") else None


def deployment_of(rs, index):
    """True when the ReplicaSet is controlled by a real, approved Deployment."""
    d = parent(rs, index)
    return bool(d) and d.get("kind") == "Deployment" and approved(meta(d).get("name", ""))


def check(items):
    by_kind = {}
    for it in items:
        by_kind.setdefault(it.get("kind"), []).append(it)
    pods = by_kind.get("Pod", [])
    res = []
    res.append(("M1", "no PersistentVolumeClaim", not by_kind.get("PersistentVolumeClaim"),
                f"pvc={len(by_kind.get('PersistentVolumeClaim', []))}"))
    irsa = [sa for sa in by_kind.get("ServiceAccount", [])
            if "eks.amazonaws.com/role-arn" in (sa.get("metadata", {}).get("annotations") or {})]
    res.append(("M2", "no ServiceAccount with an IRSA annotation", not irsa, f"annotated={len(irsa)}"))
    cred = 0
    for p in pods:
        for c in p.get("spec", {}).get("containers", []) + p.get("spec", {}).get("initContainers", []):
            if any(e.get("name") in AWS_ENV for e in c.get("env", []) or []):
                cred += 1
    res.append(("M3", "no Pod with AWS credential variables", cred == 0, f"containers_with_aws_env={cred}"))
    workloads = [w.get("metadata", {}).get("name", "") for k in ("Deployment", "StatefulSet", "DaemonSet")
                 for w in by_kind.get(k, [])]
    bad = [w for w in workloads if not approved(w)]
    # Ownership follows the real controller chain, by namespace, kind, name and UID (Codex round 2):
    # Pod -> ReplicaSet -> approved Deployment, or Pod -> approved StatefulSet/DaemonSet. A name that
    # only looks like an approved workload (a standalone ReplicaSet "prometheus-server-extra"), a
    # reference to an object that is not in the namespace, a standalone Pod or a Job's Pod fails.
    index = {(meta(o).get("namespace", ""), o.get("kind"), meta(o).get("uid")): o
             for o in items if meta(o).get("uid")}
    for rs in by_kind.get("ReplicaSet", []):
        if not deployment_of(rs, index):
            bad.append("replicaset-owner")
    for p in pods:
        owner = parent(p, index)
        kind = owner.get("kind") if owner else None
        if kind == "ReplicaSet":
            ok = deployment_of(owner, index)
        else:
            ok = kind in ("StatefulSet", "DaemonSet") and approved(meta(owner).get("name", ""))
        if not ok:
            bad.append(f"pod-owner:{kind or 'none'}")
    res.append(("M4", "only approved workloads", bool(workloads) and not bad,
                f"workloads={len(workloads)} unexpected={sorted(bad)}"))
    imgs = [c.get("image", "") for p in pods
            for c in p.get("spec", {}).get("containers", []) + (p.get("spec", {}).get("initContainers") or [])]
    unpinned = [i for i in imgs if "@sha256:" not in i]
    res.append(("M5", "every image pinned by digest", bool(imgs) and not unpinned, f"unpinned={len(unpinned)}"))
    phases = [p.get("status", {}).get("phase") for p in pods]
    res.append(("M6", "every Pod Running or Succeeded", bool(pods) and all(x in ("Running", "Succeeded") for x in phases),
                f"pods={len(pods)}"))
    return res


def main(argv=None):
    argv = list(sys.argv[1:] if argv is None else argv)
    if not argv:
        print(__doc__.split("CLI:")[1], file=sys.stderr)
        return 2
    items = []
    try:
        for p in argv:
            with open(p, encoding="utf-8") as f:
                items += json.load(f).get("items", [])
    except (OSError, ValueError) as e:
        print(f"READ_FAILED {e.__class__.__name__}", file=sys.stderr)
        return 2
    ok = True
    for cid, what, passed, detail in check(items):
        ok &= passed
        print(f"{'PASS' if passed else 'FAIL'}  {cid}  {what}  ({detail})")
    print("RESULT: " + ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
