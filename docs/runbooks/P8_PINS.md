# P8 pins: đọc lại digest provider EC2, CRD Security Group, cờ poll và giá (DRF-92, P8-T1 B)

> **TL;DR** · Để làm gì: đọc lại các pin của P8 khi cần kiểm tra hoặc khi có bản provider mới ·
> Trạng thái: chạy lần đầu 02/12, kết quả ở `docs/evidence/p8/P8-T1_PINS_20261202.md` ·
> §1–§4 không cần AWS, không cần Docker; §5 đọc account (chỉ đọc, cần MFA) · Không cài gì, không tốn tiền ·
> Khoảng 10 phút · Liên quan: SPEC-P8 P8-T1 B, §13; VERSION_MATRIX §12

Ví von: digest là **số seri** của đúng món hàng mình đã kiểm. Tag `v2.8.1` là tên hàng, có thể bị dán
sang món khác; số seri thì không. Còn CRD là **bản vẽ kỹ thuật** đi kèm: muốn biết cái tủ có ngăn nào
thì đọc bản vẽ, không đoán qua ảnh quảng cáo (ví dụ trên mạng).

Mọi lệnh chỉ **đọc**: registry API, một layer nhỏ của package, source GitHub ở tag, bảng giá công khai.
File tải về nằm ở `~/zdr-p8-pins`, **không** nằm trong repo.

## 0. Chuẩn bị

```bash
W="$HOME/zdr-p8-pins"; mkdir -p "$W/pkg" "$W/price"; cd "$W"
A="Accept: application/vnd.oci.image.index.v1+json, application/vnd.oci.image.manifest.v1+json"
tok() { timeout 20 curl -fsS "https://ghcr.io/token?service=ghcr.io&scope=repository:$1:pull" </dev/null | python -c "import sys,json;print(json.load(sys.stdin)['token'])"; }
```

`tok` xin token đọc ẩn danh. Registry `xpkg.crossplane.io` tự trả lời "hãy lấy token ở `ghcr.io/token`"
(header `www-authenticate`), nên đây là đường chính thức, không phải mẹo.

## 1. Digest của ba package

```bash
for p in provider-family-aws provider-aws-s3 provider-aws-ec2; do R=crossplane-contrib/$p; echo "$p $(timeout 30 curl -sSI -H "$A" -H "Authorization: Bearer $(tok $R)" https://xpkg.crossplane.io/v2/$R/manifests/v2.8.1 </dev/null | grep -i docker-content-digest | tr -d '\r' | cut -d' ' -f2)"; done
```

**Phải thấy:** family `sha256:ea0d1ff9…2db25f92` và s3 `sha256:4e627727…807919bd`, giống hệt
VERSION_MATRIX §7. Hai dòng này chứng minh cách đọc đúng. Dòng ec2 phải là `sha256:260e5905…d946c18c`.

**Nếu sai:** nếu family hoặc s3 khác §7 thì dừng: cách đọc sai hoặc registry đổi, đừng tin dòng ec2.
Nếu chỉ ec2 khác thì tag đã bị đẩy lại: ghi vào evidence và hỏi owner trước khi đổi pin.

## 2. Lấy `package.yaml` (layer nhỏ, khoảng 1 MB)

```bash
R=crossplane-contrib/provider-aws-ec2; T=$(tok $R)
timeout 30 curl -fsS -H "$A" -H "Authorization: Bearer $T" https://xpkg.crossplane.io/v2/$R/manifests/v2.8.1 </dev/null > index.json
M=$(python -c "import json;print([m['digest'] for m in json.load(open('index.json'))['manifests'] if m['platform']['architecture']=='amd64'][0])")
timeout 30 curl -fsS -H "$A" -H "Authorization: Bearer $T" https://xpkg.crossplane.io/v2/$R/manifests/$M </dev/null > amd64.json
D=$(python -c "import json;print([l['digest'] for l in json.load(open('amd64.json'))['layers'] if (l.get('annotations') or {}).get('io.crossplane.xpkg')=='base'][0])")
timeout 60 curl -fsSL -H "Authorization: Bearer $T" https://xpkg.crossplane.io/v2/$R/blobs/$D </dev/null -o pkg/base.tgz
echo "want $D"; echo "got  sha256:$(sha256sum pkg/base.tgz | cut -d' ' -f1)"
tar -xzf pkg/base.tgz -C pkg && ls -la pkg/package.yaml
```

**Phải thấy:** hai dòng `want`/`got` giống nhau (`sha256:730eb134…`), và `package.yaml` khoảng 9 MB.
Layer 285 MB chứa binary **không** tải.

## 3. Đọc CRD Security Group

```bash
python -I - pkg/package.yaml <<'EOF'
import sys, yaml
docs = [d for d in yaml.safe_load_all(open(sys.argv[1], encoding="utf-8")) if d]
crds = [d for d in docs if d.get("kind") == "CustomResourceDefinition"]
print("CRDs", len(crds))
for c in crds:
    k = c["spec"]["names"]["kind"]
    if c["spec"]["group"] != "ec2.aws.m.upbound.io" or "SecurityGroup" not in k: continue
    s = c["spec"]["versions"][0]["schema"]["openAPIV3Schema"]["properties"]
    print(k, "| forProvider:", sorted(s["spec"]["properties"]["forProvider"]["properties"]))
    print("   status.atProvider:", sorted(s["status"]["properties"]["atProvider"]["properties"]))
EOF
```

**Phải thấy:** `CRDs 208`; dòng `SecurityGroup` có `forProvider` **không** chứa `ingress`/`egress`,
nhưng `status.atProvider` **có** `ingress` và `egress`; có `SecurityGroupIngressRule` với
`cidrIpv4`, `ipProtocol`, `securityGroupId`, `tags`.

**Ý nghĩa:** Security Group chỉ **báo cáo** danh sách rule, không **khai báo** được. Rule khai báo là
object riêng. Đây là gốc của câu hỏi M1/M2/M3 trong spike.

## 4. Cờ `--poll` và chỗ đặt nó

```bash
timeout 30 curl -fsSL https://raw.githubusercontent.com/crossplane-contrib/provider-upjet-aws/v2.8.1/cmd/provider/ec2/zz_main.go </dev/null | grep -n '"poll"\|"sync"\|max-reconcile-rate\|0.05'
timeout 30 curl -fsSL https://raw.githubusercontent.com/crossplane/crossplane/v2.4.3/internal/controller/pkg/runtime/runtime.go </dev/null | grep -n 'ContainerName ='
```

**Phải thấy:** `poll` mặc định `10m`, `sync` `1h`, `max-reconcile-rate` `100`, jitter `0.05`; tên
container `package-runtime`. Args đặt ở `DeploymentRuntimeConfig.spec.deploymentTemplate` (mẫu YAML ở
evidence §4).

Kiểm lúc chạy (khi provider đã cài, có `--debug`):

```bash
kubectl --context zdr-eks -n crossplane-system logs deploy/<tên deployment provider-aws-ec2> | grep -m1 poll-interval
```

**Phải thấy:** đúng giá trị `--poll` đã duyệt, không phải `10m0s`.

## 5. Giá (không cần account) và engine (cần MFA)

```bash
for s in AmazonRDS AWSSecretsManager; do timeout 180 curl -fsSL https://pricing.us-east-1.amazonaws.com/offers/v1.0/aws/$s/current/us-east-1/index.json </dev/null -o price/$s.json; done; ls -la price
python -I - price <<'EOF'
import json, sys
d = sys.argv[1]
r = json.load(open(f"{d}/AmazonRDS.json")); s = json.load(open(f"{d}/AWSSecretsManager.json"))
def pr(o, sku):
    for t in o["terms"]["OnDemand"].get(sku, {}).values():
        for p in t["priceDimensions"].values(): return p["pricePerUnit"]["USD"], p["unit"]
for sku, p in r["products"].items():
    a = p["attributes"]
    if a.get("usagetype") == "InstanceUsage:db.t4g.micro" and a.get("databaseEngine") == "PostgreSQL" and a.get("deploymentOption") == "Single-AZ": print("t4g.micro", pr(r, sku))
    if a.get("usagetype") in ("RDS:GP3-Storage", "RDS:ChargedBackupUsage") and a.get("databaseEngine") == "PostgreSQL" and a.get("deploymentOption") == "Single-AZ": print(a["usagetype"], pr(r, sku))
for sku in s["products"]: print("SecretsManager", s["products"][sku]["attributes"]["usagetype"], pr(s, sku))
EOF
```

**Phải thấy:** `0.016 Hrs`, gp3 `0.115 GB-Mo`, backup `0.095 GB-Mo`, secret `0.40`, API `0.000005`
(0.05 USD cho 10 000 lượt). Khác thì ghi giá mới vào evidence, kèm ngày.

Phần cần account, chạy **trước window 04/12**, sau khi owner làm MFA refresh:

```bash
AWS_PROFILE=zdr-tf timeout 60 aws rds describe-orderable-db-instance-options --engine postgres --engine-version 17.11 --db-instance-class db.t4g.micro --region us-east-1 --query 'length(OrderableDBInstanceOptions[?StorageType==`gp3`])' </dev/null
```

**Phải thấy:** một số lớn hơn 0 (P4 thấy 5 AZ). Bằng 0 thì 17.11 không còn đặt được: dừng, báo owner.

## Dọn dẹp và hoàn tác

```bash
rm -rf "$HOME/zdr-p8-pins"
```

Runbook này không tạo gì trong repo hay trên AWS, nên không có gì khác để hoàn tác.

## Tự thử

1. Đổi `v2.8.1` thành `v2.9.0` ở §1 (chỉ đọc). Digest ec2 có đổi không? Vì sao không được tự đổi pin
   chỉ vì có bản mới (gợi ý: S2 và ADR-0003)?
2. Ở §3, `SecurityGroup` có `status.atProvider.ingress`. Hãy đoán trước: một rule lạ thêm từ ngoài sẽ hiện
   trong status nhưng có bị xoá không? Ghi dự đoán, rồi so với spike window 03/12.
