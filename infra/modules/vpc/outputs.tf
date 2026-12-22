output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr_block" {
  value = aws_vpc.this.cidr_block
}

output "vpc_arn" {
  value = aws_vpc.this.arn
}

output "subnet_ids" {
  value = [ for subnet in aws_subnet.this : subnet.id  ] 
}

output "public_subnet_ids" {
  value = [
    for key, public_subnet in aws_subnet.this : 
    public_subnet.id if var.subnets[key].tier == "public"
    ]
}

output "private_subnet_ids" {
  value = [
    for key, subnet in aws_subnet.this :
    subnet.id if var.subnets[key].tier == "private"
  ]
}

output "isolated_subnet_ids" {
  value = [
    for key, isolated_subnet in aws_subnet.this : 
    isolated_subnet.id if var.subnets[key].tier == "isolated"
    ]
}

output "subnet_ids_by_name" {
   description = "Map of subnet configuration keys to subnet IDs"

  value = {
    for name, subnet in aws_subnet.this : name => subnet.id
  }
}

output "s3_endpoint_id" {
  description = "ID of the S3 Gateway VPC endpoint"
  value       = aws_vpc_endpoint.s3.id
}

output "s3_prefix_list_id" {
  description = "AWS-managed S3 prefix list ID"
  value       = aws_vpc_endpoint.s3.prefix_list_id
}