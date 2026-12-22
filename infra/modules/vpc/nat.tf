resource "aws_eip" "nat" {
  for_each = local.nat_gateway_subnets

  domain = "vpc"

  tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Name        = "${var.project_name}-${var.environment}-${each.key}-eip"
  })
}

resource "aws_nat_gateway" "this" {
  for_each = local.nat_gateway_subnets

  allocation_id     = aws_eip.nat[each.key].id
  subnet_id         = try(aws_subnet.this[each.value].id, null)
  connectivity_type = "public"
  availability_mode = "zonal"

  tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Name        = "${var.project_name}-${var.environment}-${each.key}-nat"
  })

  lifecycle {
    precondition {
      condition = try(
        var.subnets[each.value].tier == "public",
        false
      )

      error_message = "Each NAT Gateway requires an existing public subnet."
    }
  }

  depends_on = [aws_internet_gateway.this]
}