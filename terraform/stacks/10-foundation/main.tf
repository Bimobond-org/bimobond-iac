locals {
  tags = {
    env         = var.env
    layer       = "foundation"
    owner       = "devops"
    managed_by  = "terraform"
    cost_center = var.cost_center
  }

  name_prefix = "bimobond-${var.env}"

  public_cidrs = [for s in values(var.subnets) : s.cidr_block if s.tier == "public"]
  app_cidrs    = [for s in values(var.subnets) : s.cidr_block if s.tier == "app"]
  data_cidrs   = [for s in values(var.subnets) : s.cidr_block if s.tier == "data"]
}

module "vpc" {
  source = "../../modules/vpc"

  name       = local.name_prefix
  cidr_block = var.vpc_cidr
  subnets    = var.subnets
  tags       = local.tags
}

module "security_groups" {
  source = "../../modules/security-groups"

  name_prefix = local.name_prefix
  tags        = local.tags

  groups = {
    # BimoBond pods on managed TKE super nodes. Pods take ENI IPs from the app
    # subnets, so traffic reaching them arrives from the public (CLB) subnets.
    # With pass-to-target CLBs, client source IPs are preserved onto the pod ENI,
    # so app SG must also allow VPC peers (e.g. Argo → Redis :6379).
    app = {
      description = "BimoBond pods: backend, web, dashboard"
      ingress = concat(
        flatten([
          for c in local.public_cidrs : [for p in var.app_ports : "ACCEPT#${c}#${p}#TCP"]
        ]),
        # Argo Redis + repo-server RPC (eklet ENI SG; ClusterIP dead → pod IP / CLB)
        [for c in local.app_cidrs : "ACCEPT#${c}#6379#TCP"],
        [for c in local.app_cidrs : "ACCEPT#${c}#8081#TCP"],
      )
      egress = ["ACCEPT#0.0.0.0/0#ALL#ALL"]
    }

    # Data tier: PostgreSQL and Redis reachable only from the app subnets.
    data = {
      description = "TencentDB PostgreSQL and Redis"
      ingress = flatten([
        for c in local.app_cidrs : [
          "ACCEPT#${c}#5432#TCP",
          "ACCEPT#${c}#6379#TCP",
        ]
      ])
      egress = ["ACCEPT#0.0.0.0/0#ALL#ALL"]
    }

    # Ubuntu Desktop bastion: SSH (22) + RDP/xrdp (3389) from VPN client pool + break-glass admin_cidrs.
    # No public IP on bastion; SSL VPN lands in 30-platform.
    ops = {
      description = "Ops Ubuntu Desktop bastion (VPN-only SSH+RDP)"
      ingress = concat(
        [for c in var.admin_cidrs : "ACCEPT#${c}#22#TCP"],
        [for c in var.admin_cidrs : "ACCEPT#${c}#3389#TCP"],
        ["ACCEPT#${var.vpn_client_cidr}#22#TCP"],
        ["ACCEPT#${var.vpn_client_cidr}#3389#TCP"],
      )
      egress = ["ACCEPT#0.0.0.0/0#ALL#ALL"]
    }

    # Public CLB: SG shell only. Origin ACL rules live in 30-platform (address templates;
    # gaz CIDR list exceeds lite-rule / 20-per-template console quota).
    clb-public = {
      description      = "Public CLB — EdgeOne origin only (rules in 30-platform)"
      ingress          = []
      egress           = []
      manage_lite_rule = false
    }

    # Internal CLB: dashboard + Argo Redis VIP from VPC; dashboard from SSL VPN.
    clb-internal = {
      description = "Internal CLB — dashboard / Argo Redis (VPN / VPC)"
      ingress = [
        "ACCEPT#${var.vpc_cidr}#80#TCP",
        "ACCEPT#${var.vpn_client_cidr}#80#TCP",
        # Eklet Argo pods reach Redis via intranet CLB VIP (ClusterIP broken).
        "ACCEPT#${var.vpc_cidr}#6379#TCP",
      ]
      egress = ["ACCEPT#0.0.0.0/0#ALL#ALL"]
    }
  }
}
