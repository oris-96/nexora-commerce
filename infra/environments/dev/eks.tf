module "eks_iam" {
  count  = var.enable_eks ? 1 : 0
  source = "../../modules/eks-iam"

  project_name = var.project_name
  environment  = var.environment

  permissions_boundary_arns = {
    cluster = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
    cni     = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
    node    = "arn:aws:iam::416716458292:policy/nexora-commerce-dev-eks-node-boundary"
  }

  tags = {
    Purpose = "EKSWorkloadAndPlatformIdentity"
  }
}

module "eks" {
  enable_sigstore_admission = var.enable_sigstore_admission
  count                     = var.enable_eks ? 1 : 0
  source                    = "../../modules/eks"

  project_name    = var.project_name
  environment     = var.environment
  cluster_version = var.eks_cluster_version

  # Networking
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnet_ids
  s3_prefix_list_id  = module.vpc.s3_prefix_list_id

  endpoint_client_security_group_id = (
    module.eks_endpoints[0].client_security_group_id
  )

  # IAM identities
  cluster_role_arn = module.eks_iam[0].cluster_role_arn
  node_role_arn    = module.eks_iam[0].node_role_arn
  vpc_cni_role_arn = module.eks_iam[0].vpc_cni_role_arn

  # Encryption
  kms_key_arn = "arn:aws:kms:us-east-1:416716458292:key/f6e68225-b78c-4683-a089-660c412f9e45"

  # Worker nodes
  instance_types = ["t3.medium"]

  node_scaling = {
    min     = 1
    desired = 2
    max     = 3
  }

  # Managed add-ons
  addon_versions = var.eks_addon_versions

  # Kubernetes administrative access is managed separately
  access_entries = {}

  tags = {
    Purpose = "PrivateKubernetesPlatform"
  }

  depends_on = [
    module.eks_endpoints,
    module.eks_iam
  ]
}

