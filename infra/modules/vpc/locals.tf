locals {
  subnet_tiers = toset(["public", "isolated"])

  private_subnets = {
    for key, subnet in var.subnets :
    key => subnet
    if subnet.tier == "private"
  }

  public_subnets = {
    for key, subnet in var.subnets :
    key => subnet
    if subnet.tier == "public"
  }

  private_availability_zones = toset([
    for subnet in values(local.private_subnets) :
    subnet.availability_zone
  ])

  public_subnets_by_az = {
    for key, subnet in local.public_subnets :
    subnet.availability_zone => key...
  }

  nat_gateway_subnets = (
    var.nat_gateway_mode == "single" ? {
      single = var.nat_gateway_subnet_key
    } :
    var.nat_gateway_mode == "per_az" ? {
      for az in local.private_availability_zones :
      az => try(sort(local.public_subnets_by_az[az])[0], null)
    } : {}
  )
}