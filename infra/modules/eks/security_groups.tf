resource "aws_security_group" "nodes" {
  name        = "${var.project_name}-${var.environment}-eks-node-sg"
  description = "Private EKS worker node communication"
  vpc_id      = var.vpc_id

  tags = {
    Name      = "${var.project_name}-${var.environment}-eks-node-sg"
    Component = "EKSNetworkSecurity"
  }
}

resource "aws_vpc_security_group_egress_rule" "nodes_to_cluster" {
  security_group_id = aws_security_group.nodes.id

  referenced_security_group_id = (
    aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  )

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "Worker nodes to Kubernetes API"
}

resource "aws_vpc_security_group_ingress_rule" "cluster_from_nodes" {
  security_group_id = (
    aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  )

  referenced_security_group_id = aws_security_group.nodes.id

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "Kubernetes API requests from worker nodes"
}

resource "aws_vpc_security_group_ingress_rule" "nodes_from_cluster" {
  security_group_id = aws_security_group.nodes.id

  referenced_security_group_id = (
    aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  )

  ip_protocol = "tcp"
  from_port   = 10250
  to_port     = 10250

  description = "Control plane communication with kubelet"
}

resource "aws_vpc_security_group_ingress_rule" "node_to_node" {
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = aws_security_group.nodes.id

  ip_protocol = "-1"

  description = "Internal Kubernetes node communication"
}

resource "aws_vpc_security_group_egress_rule" "node_to_node" {
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = aws_security_group.nodes.id

  ip_protocol = "-1"

  description = "Internal Kubernetes node communication"
}

resource "aws_vpc_security_group_egress_rule" "nodes_to_s3" {
  security_group_id = aws_security_group.nodes.id
  prefix_list_id    = var.s3_prefix_list_id

  ip_protocol = "tcp"
  from_port   = 443
  to_port     = 443

  description = "ECR container image layers through S3 endpoint"
}
resource "aws_vpc_security_group_ingress_rule" "admission_webhooks" {
  count                        = var.enable_sigstore_admission ? 1 : 0
  security_group_id            = aws_security_group.nodes.id
  referenced_security_group_id = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 8443
  to_port                      = 8443
  description                  = "EKS control plane to Sigstore admission webhook"
}
