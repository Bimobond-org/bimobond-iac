resource "tencentcloud_vpc" "this" {
  name       = var.name
  cidr_block = var.cidr_block
  tags       = var.tags
}

resource "tencentcloud_subnet" "this" {
  for_each = var.subnets

  vpc_id            = tencentcloud_vpc.this.id
  name              = "${var.name}-${each.key}"
  cidr_block        = each.value.cidr_block
  availability_zone = each.value.availability_zone
  is_multicast      = false

  tags = merge(var.tags, { tier = each.value.tier })
}
