variable "vpc_id" { type = string }
variable "public_subnet_ids" { type = list(string) }
variable "azs" { type = list(string) }

resource "aws_eip" "nat_eip" {
  count = length(var.public_subnet_ids)
  vpc = true
  tags = { Name = "nat-eip-${count.index+1}" }
}

resource "aws_nat_gateway" "nat" {
  count = length(var.public_subnet_ids)
  allocation_id = aws_eip.nat_eip[count.index].id
  subnet_id = var.public_subnet_ids[count.index]
  tags = { Name = "nat-${count.index+1}" }
  depends_on = []
}

# Attach NAT route to private route tables from vpc module by looking up route tables with tags
data "aws_route_tables" "private_rts" {
  filter { name = "tag:Name"; values = ["private-rt-*"] }
}

# Instead of relying on data, we expect that private route table ids are created in vpc module and accessible by module consumer.
# To keep this module simple, we will provision NATs only and output them for consumer to wire routes if desired.

output "nat_gateway_ids" { value = aws_nat_gateway.nat[*].id }
output "nat_eip_allocation_ids" { value = aws_eip.nat_eip[*].id }
