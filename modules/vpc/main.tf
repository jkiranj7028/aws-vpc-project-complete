variable "region" { type = string }
variable "azs" { type = list(string) }
variable "vpc_cidr" { type = string }

resource "aws_vpc" "this" {
  cidr_block = var.vpc_cidr
  enable_dns_support = true
  enable_dns_hostnames = true
  tags = { Name = "prod-vpc" }
}

# Public subnets (3)
resource "aws_subnet" "public" {
  count = length(var.azs)
  vpc_id = aws_vpc.this.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index + 1) # quick deterministic split
  availability_zone = var.azs[count.index]
  map_public_ip_on_launch = true
  tags = { Name = "public-${count.index+1}" }
}

# Private app subnets
resource "aws_subnet" "private" {
  count = length(var.azs)
  vpc_id = aws_vpc.this.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index + 10)
  availability_zone = var.azs[count.index]
  map_public_ip_on_launch = false
  tags = { Name = "private-app-${count.index+1}" }
}

# DB subnets
resource "aws_subnet" "db" {
  count = length(var.azs)
  vpc_id = aws_vpc.this.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index + 20)
  availability_zone = var.azs[count.index]
  map_public_ip_on_launch = false
  tags = { Name = "private-db-${count.index+1}" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.this.id
  tags = { Name = "prod-igw" }
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.this.id
  route { cidr_block = "0.0.0.0/0"; gateway_id = aws_internet_gateway.igw.id }
  tags = { Name = "public-rt" }
}

resource "aws_route_table_association" "public_assoc" {
  count = length(aws_subnet.public)
  subnet_id = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public_rt.id
}

# Private route tables (one per AZ; NAT gateway attachments handled in nat module)
resource "aws_route_table" "private_rt" {
  count = length(var.azs)
  vpc_id = aws_vpc.this.id
  tags = { Name = "private-rt-${count.index+1}" }
}

resource "aws_route_table_association" "private_assoc" {
  count = length(aws_subnet.private)
  subnet_id = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private_rt[count.index].id
}

# DB route table - DB subnets do not have default route to internet
resource "aws_route_table" "db_rt" {
  vpc_id = aws_vpc.this.id
  tags = { Name = "db-rt" }
}

resource "aws_route_table_association" "db_assoc" {
  count = length(aws_subnet.db)
  subnet_id = aws_subnet.db[count.index].id
  route_table_id = aws_route_table.db_rt.id
}

# VPC endpoint for S3 (gateway)
resource "aws_vpc_endpoint" "s3" {
  vpc_id = aws_vpc.this.id
  service_name = "com.amazonaws.${var.region}.s3"
  route_table_ids = concat([aws_route_table.public_rt.id], aws_route_table.private_rt[*].id)
  vpc_endpoint_type = "Gateway"
  tags = { Name = "s3-endpoint" }
}

output "vpc_id" { value = aws_vpc.this.id }
output "public_subnet_ids" { value = aws_subnet.public[*].id }
output "private_subnet_ids" { value = aws_subnet.private[*].id }
output "db_subnet_ids" { value = aws_subnet.db[*].id }
