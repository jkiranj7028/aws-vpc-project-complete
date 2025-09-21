variable "vpc_id" { type = string }
variable "db_subnet_ids" { type = list(string) }
variable "db_username" { type = string }
variable "db_password" { type = string }

resource "aws_db_subnet_group" "db_subnets" {
  name       = "prod-db-subnet-group-${substr(md5(timestamp()),0,6)}"
  subnet_ids = var.db_subnet_ids
  tags = { Name = "prod-db-subnet-group" }
}

resource "aws_security_group" "db_sg" {
  name = "sg-db"
  vpc_id = var.vpc_id
  ingress { from_port = 5432; to_port = 5432; protocol = "tcp"; cidr_blocks = ["10.0.0.0/8"] } # restrict to VPC CIDR
  egress { from_port = 0; to_port = 0; protocol = "-1"; cidr_blocks = ["0.0.0.0/0"] }
}

resource "aws_db_instance" "postgres" {
  identifier = "prod-db-${substr(md5(timestamp()),0,6)}"
  engine = "postgres"
  engine_version = "15.3"
  instance_class = "db.t3.micro"
  allocated_storage = 20
  name = "prodapp"
  username = var.db_username
  password = var.db_password
  db_subnet_group_name = aws_db_subnet_group.db_subnets.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  multi_az = true
  skip_final_snapshot = true
  publicly_accessible = false
  backup_retention_period = 7
  deletion_protection = false
  tags = { Name = "prod-db" }
}

output "db_endpoint" { value = aws_db_instance.postgres.address }
output "db_sg_id" { value = aws_security_group.db_sg.id }
output "db_subnet_group" { value = aws_db_subnet_group.db_subnets.name }
