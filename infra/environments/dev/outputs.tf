output "network_validation" {
  value = {
    total_subnets    = length(module.vpc.subnet_ids)
    public_subnets   = length(module.vpc.public_subnet_ids)
    private_subnets  = length(module.vpc.private_subnet_ids)
    isolated_subnets = length(module.vpc.isolated_subnet_ids)
    subnet_names     = keys(module.vpc.subnet_ids_by_name)
  }
}