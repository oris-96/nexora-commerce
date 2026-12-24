locals {
  name_prefix = join("-", compact([
    var.project_name,
    var.environment,
    var.name_suffix
  ]))

  common_tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Component   = "PrivateConnectivity"
  })
}

resource "aws_security_group" "client" {
  #checkov:skip=CKV2_AWS_5:SEC-EX-009 - Client SG attached by consuming modules; attachment verified during runtime validation.
  name        = "${local.name_prefix}-endpoint-client-sg"
  description = "Approved clients of private AWS endpoints"
  vpc_id      = var.vpc_id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-endpoint-client-sg"
  })
}

resource "aws_security_group" "endpoint" {
  name        = "${local.name_prefix}-interface-endpoint-sg"
  description = "Restrict interface endpoint access to approved clients"
  vpc_id      = var.vpc_id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-interface-endpoint-sg"
  })
}

resource "aws_vpc_security_group_ingress_rule" "endpoint_https" {
  security_group_id            = aws_security_group.endpoint.id
  referenced_security_group_id = aws_security_group.client.id

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "HTTPS from approved endpoint clients"
}

resource "aws_vpc_security_group_egress_rule" "client_https" {
  security_group_id            = aws_security_group.client.id
  referenced_security_group_id = aws_security_group.endpoint.id

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "HTTPS to approved interface endpoints"
}

resource "aws_vpc_endpoint" "this" {
  for_each = var.endpoints

  vpc_id              = var.vpc_id
  service_name        = each.value.service_name
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.subnet_ids
  private_dns_enabled = each.value.private_dns_enabled

  security_group_ids = [
    aws_security_group.endpoint.id
  ]

  policy = each.value.policy

  tags = merge(local.common_tags, {
    Name    = "${local.name_prefix}-${each.key}-endpoint"
    Service = each.key
  })
}