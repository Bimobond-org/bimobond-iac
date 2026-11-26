resource "tencentcloud_security_group" "this" {
  for_each = var.groups

  name        = "${var.name_prefix}-${each.key}"
  description = each.value.description
  tags        = var.tags
}

resource "tencentcloud_security_group_lite_rule" "this" {
  for_each = { for k, v in var.groups : k => v if v.manage_lite_rule }

  security_group_id = tencentcloud_security_group.this[each.key].id
  ingress           = each.value.ingress
  egress            = each.value.egress
}
