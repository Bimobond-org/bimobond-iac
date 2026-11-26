#!/usr/bin/env bash
# Read-only inventory of IAC-matrix Tencent products in Riyadh.
# Requires: tccli, TENCENTCLOUD_SECRET_ID, TENCENTCLOUD_SECRET_KEY
# Usage:
#   export TENCENTCLOUD_REGION=me-saudi-arabia
#   bash ansible/scripts/tencent-inventory-riyadh.sh

set -u

REGION="${TENCENTCLOUD_REGION:-me-saudi-arabia}"
export TENCENTCLOUD_REGION="$REGION"

if ! command -v tccli >/dev/null 2>&1; then
  echo "ERROR: tccli not found on PATH"
  exit 1
fi

if [[ -z "${TENCENTCLOUD_SECRET_ID:-}" || -z "${TENCENTCLOUD_SECRET_KEY:-}" ]]; then
  echo "ERROR: set TENCENTCLOUD_SECRET_ID and TENCENTCLOUD_SECRET_KEY"
  exit 1
fi

echo "=== Tencent inventory region=${REGION} $(date -Iseconds) ==="
echo

classify() {
  local err="$1"
  if echo "$err" | grep -qiE 'UnauthorizedOperation|AuthFailure|not activated|not open|have not opened|ProductNotActivated|FailedOperation.NotActivated|ResourceInsufficient.Subscription'; then
    echo "NEED_ACTIVATE"
  elif echo "$err" | grep -qiE 'UnsupportedRegion|UnsupportedArea|InvalidRegion|RegionNotFound'; then
    echo "UNSUPPORTED"
  elif echo "$err" | grep -qiE 'UnknownCommand|invalid choice|No such command|is not an available|usage: tccli'; then
    echo "SKIP_NO_CLI"
  else
    echo "ERROR"
  fi
}

# probe NAME SERVICE ACTION [extra --flags...] [-- COUNT_PYTHON_EXPR]
# COUNT_PYTHON_EXPR uses d = parsed JSON (tccli Response body).
probe() {
  local name="$1"
  local service="$2"
  local action="$3"
  shift 3

  local count_expr=""
  local -a extra=()
  while [[ $# -gt 0 ]]; do
    if [[ "$1" == "--" ]]; then
      shift
      count_expr="${1:-}"
      break
    fi
    extra+=("$1")
    shift
  done

  local out err rc
  err="$(mktemp)"
  set +e
  out="$(tccli "$service" "$action" --region "$REGION" "${extra[@]}" 2>"$err")"
  rc=$?
  set -e

  if [[ $rc -ne 0 ]]; then
    local status msg
    status="$(classify "$(cat "$err")")"
    msg="$(tr '\n' ' ' <"$err" | sed 's/  */ /g' | cut -c1-180)"
    printf '%-22s %-14s %s\n' "$name" "$status" "$msg"
    rm -f "$err"
    return 0
  fi

  if [[ -n "$count_expr" ]]; then
    local n
    n="$(COUNT_EXPR="$count_expr" python3 -c '
import json, os, sys
d = json.load(sys.stdin)
print(eval(os.environ["COUNT_EXPR"], {"d": d}))
' <<<"$out" 2>/dev/null || echo "?")"
    if [[ "$n" == "0" ]]; then
      printf '%-22s %-14s count=0 (API OK)\n' "$name" "EMPTY"
    else
      printf '%-22s %-14s count=%s\n' "$name" "OK" "$n"
    fi
  else
    printf '%-22s %-14s API OK\n' "$name" "OK"
  fi
  rm -f "$err"
}

probe VPC            vpc DescribeVpcs --Limit 100 -- \
  'len(d.get("VpcSet") or [])'

probe Subnet         vpc DescribeSubnets --Limit 100 -- \
  'len(d.get("SubnetSet") or [])'

probe SecurityGroup  vpc DescribeSecurityGroups --Limit 100 -- \
  'len(d.get("SecurityGroupSet") or [])'

probe NAT            vpc DescribeNatGateways --Limit 100 -- \
  'len(d.get("NatGatewaySet") or [])'

probe VPN_Gateway    vpc DescribeVpnGateways --Limit 100 -- \
  'len(d.get("VpnGatewaySet") or [])'

probe CLB            clb DescribeLoadBalancers --Limit 100 -- \
  'len(d.get("LoadBalancerSet") or [])'

probe CVM            cvm DescribeInstances --Limit 100 -- \
  'len(d.get("InstanceSet") or [])'

probe TKE_Cluster    tke DescribeClusters --Limit 100 -- \
  'len(d.get("Clusters") or [])'

probe PostgreSQL     postgres DescribeDBInstances --Limit 100 -- \
  'len(d.get("DBInstanceSet") or [])'

probe Redis          redis DescribeInstances --Limit 100 -- \
  'len(d.get("InstanceSet") or [])'

probe COS_Buckets    cos GetService -- \
  'len(d.get("Buckets") or d.get("AllBucket") or [])'

probe KMS_Keys       kms ListKeyDetail --Limit 100 --Offset 0 -- \
  'len(d.get("KeyMetadatas") or [])'

probe SSM_Secrets    ssm ListSecrets --Limit 100 --Offset 0 -- \
  'len(d.get("SecretList") or d.get("SecretIds") or [])'

probe TEO_Zones      teo DescribeZones --Limit 100 --Offset 0 -- \
  'len(d.get("ZoneList") or d.get("Zones") or [])'

probe SSL_Certs      ssl DescribeCertificates --Limit 100 --Offset 0 -- \
  'len(d.get("Certificates") or [])'

probe CLS_Topics     cls DescribeTopics --Offset 0 --Limit 50 -- \
  'len(d.get("Topics") or [])'

probe Monitor_Alarms monitor DescribeAlarmPolicies --PageNumber 1 --PageSize 10 -- \
  'int(d.get("TotalCount") or len(d.get("Policies") or []) or 0)'

probe TMP_Instances  monitor DescribePrometheusInstances --Offset 0 --Limit 20 -- \
  'len(d.get("Instances") or d.get("InstanceSet") or [])'

probe TMG_Instances  grafana DescribeGrafanaInstances --Offset 0 --Limit 20 -- \
  'len(d.get("Instances") or [])'

probe APM_Instances  apm DescribeApmInstances --Offset 0 --Limit 20 -- \
  'len(d.get("Instances") or [])'

probe RUM_Projects   rum DescribeProjects --Offset 0 --Limit 20 -- \
  'len(d.get("ProjectSet") or d.get("Projects") or [])'

probe SES            ses ListEmailIdentities --Limit 50 --Offset 0 -- \
  'len(d.get("EmailIdentities") or d.get("Identities") or [])'

probe MPS            mps DescribeWorkflows --Offset 0 --Limit 20 -- \
  'len(d.get("WorkflowSet") or d.get("WorkflowInfoSet") or [])'

probe DNSPod_Domains dnspod DescribeDomainList --Limit 50 --Offset 0 -- \
  'len(d.get("DomainList") or [])'

echo
echo "=== done ==="
echo "Legend: OK=resources|EMPTY=API ok 0|NEED_ACTIVATE|UNSUPPORTED|SKIP_NO_CLI|ERROR"
