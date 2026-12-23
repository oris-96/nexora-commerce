resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(
    var.tags,
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Name        = "${var.project_name}-${var.environment}-igw"
    }
  )
}

resource "aws_route_table" "this" {
  for_each = local.subnet_tiers
  vpc_id   = aws_vpc.this.id
  tags = merge(
    var.tags,
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Name        = "${var.project_name}-${var.environment}-${each.value}-rt"
      Tier        = each.value
    }
  )
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.this["public"].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route" "private_internet" {
  for_each = (
    var.nat_gateway_mode != "none"
    ? local.private_availability_zones
    : toset([])
  )

  route_table_id         = aws_route_table.private[each.key].id
  destination_cidr_block = "0.0.0.0/0"

  nat_gateway_id = aws_nat_gateway.this[
    var.nat_gateway_mode == "single" ? "single" : each.key
  ].id
}

resource "aws_route_table_association" "this" {
  for_each = var.subnets

  subnet_id = aws_subnet.this[each.key].id

  route_table_id = (
    each.value.tier == "private"
    ? aws_route_table.private[each.value.availability_zone].id
    : aws_route_table.this[each.value.tier].id
  )
}
resource "aws_route_table" "private" {
  for_each = local.private_availability_zones

  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Name        = "${var.project_name}-${var.environment}-${each.key}-private-rt"
    Tier        = "private"
  })
}