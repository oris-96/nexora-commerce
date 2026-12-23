locals {
  security_groups = {
    alb            = "Public application load balancer"
    payment        = "Payment application workload"
    payment-db     = "Payment PostgreSQL database"
    reconciliation = "Payment reconciliation workload"
  }
}

resource "aws_security_group" "this" {
  #checkov:skip=CKV2_AWS_5:SEC-EX-001 - Security groups are provisioned before dependent workloads; reassess during workload integration.
  for_each = local.security_groups

  name        = "${var.project_name}-${var.environment}-${each.key}-sg"
  description = each.value
  vpc_id      = module.vpc.vpc_id

  tags = {
    Name      = "${var.project_name}-${var.environment}-${each.key}-sg"
    Component = "NetworkSecurity"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_https" {
  security_group_id = aws_security_group.this["alb"].id

  description = "Customer HTTPS traffic"
  cidr_ipv4   = "0.0.0.0/0"
  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
}

resource "aws_vpc_security_group_ingress_rule" "payment_from_alb" {
  security_group_id = aws_security_group.this["payment"].id

  referenced_security_group_id = aws_security_group.this["alb"].id

  description = "Application traffic from ALB"
  ip_protocol = "tcp"
  from_port   = 8080
  to_port     = 8080
}

resource "aws_vpc_security_group_ingress_rule" "database_from_payment" {
  security_group_id = aws_security_group.this["payment-db"].id

  referenced_security_group_id = aws_security_group.this["payment"].id

  description = "PostgreSQL access from payment service"
  ip_protocol = "tcp"
  from_port   = 5432
  to_port     = 5432
}

resource "aws_vpc_security_group_egress_rule" "alb_to_payment" {
  security_group_id = aws_security_group.this["alb"].id

  referenced_security_group_id = aws_security_group.this["payment"].id

  description = "Forward requests to payment service"
  ip_protocol = "tcp"
  from_port   = 8080
  to_port     = 8080
}

resource "aws_vpc_security_group_egress_rule" "payment_to_database" {
  security_group_id = aws_security_group.this["payment"].id

  referenced_security_group_id = aws_security_group.this["payment-db"].id

  description = "Payment database connectivity"
  ip_protocol = "tcp"
  from_port   = 5432
  to_port     = 5432
}

resource "aws_vpc_security_group_egress_rule" "reconciliation_to_s3" {
  security_group_id = aws_security_group.this["reconciliation"].id

  prefix_list_id = module.vpc.s3_prefix_list_id

  description = "HTTPS connectivity to regional S3"
  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443
}