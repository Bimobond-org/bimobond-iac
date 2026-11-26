output "nat_gateway_id" {
  description = "NAT gateway ID."
  value       = tencentcloud_nat_gateway.this.id
}

output "nat_eip" {
  description = "Public EIP bound to NAT."
  value       = tencentcloud_eip.nat.public_ip
}

output "vpn_gateway_id" {
  description = "SSL VPN gateway ID (null if VPN slice disabled)."
  value       = try(tencentcloud_vpn_gateway.ssl[0].id, null)
}

output "vpn_gateway_public_ip" {
  description = "SSL VPN gateway public IP for client config."
  value       = try(tencentcloud_vpn_gateway.ssl[0].public_ip_address, null)
}

output "vpn_ssl_server_id" {
  description = "SSL VPN server ID."
  value       = try(tencentcloud_vpn_ssl_server.this[0].id, null)
}

output "vpn_ssl_client_id" {
  description = "SSL VPN admin client ID (download config from console)."
  value       = try(tencentcloud_vpn_ssl_client.admin[0].id, null)
}

output "bastion_instance_id" {
  description = "Ubuntu Desktop bastion instance ID."
  value       = try(tencentcloud_instance.bastion[0].id, null)
}

output "bastion_private_ip" {
  description = "Bastion private IP (RDP/SSH after VPN)."
  value       = try(tencentcloud_instance.bastion[0].private_ip, null)
}

output "bastion_pem_path" {
  description = "Local path to bastion SSH private key (gitignored)."
  value       = var.enable_vpn_bastion ? var.bastion_pem_path : null
}

output "bastion_rdp_user" {
  description = "RDP username on the Desktop bastion."
  value       = var.enable_vpn_bastion ? "ubuntu" : null
}

output "bastion_rdp_password" {
  description = "RDP password for ubuntu (sensitive)."
  value       = try(random_password.bastion_desktop[0].result, null)
  sensitive   = true
}

output "clb_public_id" {
  description = "Public OPEN CLB ID."
  value       = try(tencentcloud_clb_instance.public[0].id, null)
}

output "clb_public_vip" {
  description = "Public CLB VIP when static; null for Dynamic VIP CLBs."
  value       = try(tencentcloud_clb_instance.public[0].clb_vips[0], null)
}

output "clb_public_domain" {
  description = "Public CLB domain (EdgeOne origin for Dynamic VIP)."
  value       = try(tencentcloud_clb_instance.public[0].domain, null)
}

output "clb_internal_id" {
  description = "Internal CLB ID (dashboard)."
  value       = try(tencentcloud_clb_instance.internal[0].id, null)
}

output "clb_internal_vip" {
  description = "Internal CLB VIP."
  value       = try(tencentcloud_clb_instance.internal[0].clb_vips[0], null)
}

output "edgeone_zone_id" {
  description = "EdgeOne zone/site ID."
  value       = try(tencentcloud_teo_zone.this[0].id, null)
}

output "edgeone_zone_name" {
  description = "EdgeOne zone name."
  value       = var.enable_clb_edgeone ? var.edgeone_zone_name : null
}

output "edgeone_web_hostname" {
  description = "EdgeOne web acceleration hostname."
  value       = var.enable_clb_edgeone ? local.edgeone_web_host : null
}

output "edgeone_socket_hostname" {
  description = "EdgeOne socketio acceleration hostname."
  value       = var.enable_clb_edgeone ? local.edgeone_socket_host : null
}

output "edgeone_api_hostname" {
  description = "EdgeOne rest-api acceleration hostname (api.<env>.<zone>)."
  value       = var.enable_clb_edgeone ? local.edgeone_api_host : null
}

output "edgeone_ownership_verification" {
  description = "DNS records required to verify EdgeOne zone ownership."
  value       = try(tencentcloud_teo_zone.this[0].ownership_verification, null)
}

output "edgeone_origin_ipv4_cidrs" {
  description = "EdgeOne origin-pull IPv4 CIDRs for clb-public SG allowlist (paste into env.hcl edgeone_origin_cidrs)."
  value       = local.edgeone_origin_ipv4
}

output "tke_cluster_id" {
  description = "Managed TKE cluster ID."
  value       = try(tencentcloud_kubernetes_cluster.this[0].id, null)
}

output "tke_cluster_version" {
  description = "Managed TKE Kubernetes version."
  value       = try(tencentcloud_kubernetes_cluster.this[0].cluster_version, null)
}

output "tke_serverless_node_pool_id" {
  description = "Serverless/super node pool ID."
  value       = try(tencentcloud_kubernetes_serverless_node_pool.super[0].id, null)
}

output "tke_cluster_external_endpoint" {
  description = "Public kube-apiserver endpoint (null when internet disabled)."
  value       = try(tencentcloud_kubernetes_cluster_endpoint.this[0].cluster_external_endpoint, null)
}

output "tke_cluster_intranet_endpoint" {
  description = "Intranet kube-apiserver endpoint (VPN/bastion)."
  value       = try(tencentcloud_kubernetes_cluster_endpoint.this[0].pgw_endpoint, null)
}

output "kube_config" {
  description = "Public kubeconfig when internet enabled (sensitive; prefer kube_config_intranet)."
  value       = try(tencentcloud_kubernetes_cluster_endpoint.this[0].kube_config, null)
  sensitive   = true
}

output "kube_config_intranet" {
  description = "Intranet kubeconfig for kubectl over SSL VPN / bastion (sensitive)."
  value       = try(tencentcloud_kubernetes_cluster_endpoint.this[0].kube_config_intranet, null)
  sensitive   = true
}

output "api_gateway_id" {
  description = "Cloud Native API Gateway ID (rest-api)."
  value       = try(tencentcloud_tse_cngw_gateway.rest[0].id, null)
}

output "api_gateway_public_ips" {
  description = "CNAG public IPs (empty while internet_max_bandwidth_out=0)."
  value       = try(tencentcloud_tse_cngw_gateway.rest[0].public_ip_addresses, null)
}

output "api_gateway_service_id" {
  description = "CNAG upstream service ID for rest-api → public CLB."
  value       = try(tencentcloud_tse_cngw_service.rest_api[0].service_id, null)
}

output "api_gateway_route_id" {
  description = "CNAG route ID for api.<env>.<zone>."
  value       = try(tencentcloud_tse_cngw_route.rest_api[0].route_id, null)
}
