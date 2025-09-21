variable "region" {
  type = string
  default = "ap-south-1"
}

variable "azs" {
  type = list(string)
  default = ["ap-south-1a","ap-south-1b","ap-south-1c"]
}

variable "vpc_cidr" {
  type = string
  default = "10.0.0.0/16"
}

variable "db_username" {
  type = string
  default = "dbadmin"
}

variable "db_password" {
  type = string
  description = "RDS password (sensitive)"
  type = string
  sensitive = true
}

variable "key_pair_name" {
  type = string
  default = ""
  description = "Optional ec2 key pair name for SSH (SSM is enabled by default). Leave blank if you don't want SSH."
}
