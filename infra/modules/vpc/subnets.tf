resource "aws_subnet" "this" {
  vpc_id                  = aws_vpc.this.id
  for_each                = var.subnets
  availability_zone       = each.value.availability_zone
  cidr_block              = each.value.cidr_block
  map_public_ip_on_launch = false
  tags = merge(
    var.tags,
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Name        = "${var.project_name}-${var.environment}-${each.key}"
      Tier        = each.value.tier
    }
  )
}