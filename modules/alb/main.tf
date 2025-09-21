variable "vpc_id" { type = string }
variable "public_subnet_ids" { type = list(string) }
variable "private_subnet_ids" { type = list(string) }
variable "key_pair" { type = string }

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners = ["amazon"]
  filter { name = "name"; values = ["amzn2-ami-hvm-*-x86_64-gp2"] }
}

resource "aws_iam_role" "ec2_ssm" {
  name = "ec2-ssm-role-${substr(md5(timestamp()),0,6)}"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

data "aws_iam_policy_document" "ec2_assume_role" {
  statement { actions = ["sts:AssumeRole"]; principals { type = "Service"; identifiers = ["ec2.amazonaws.com"] } }
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "ec2-instance-profile-${substr(md5(timestamp()),0,6)}"
  role = aws_iam_role.ec2_ssm.name
}

resource "aws_iam_role_policy_attachment" "ssm_attach" {
  role = aws_iam_role.ec2_ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_security_group" "alb_sg" {
  name = "sg-alb"
  vpc_id = var.vpc_id
  ingress { description = "HTTP"; from_port = 80; to_port = 80; protocol = "tcp"; cidr_blocks = ["0.0.0.0/0"] }
  ingress { description = "HTTPS"; from_port = 443; to_port = 443; protocol = "tcp"; cidr_blocks = ["0.0.0.0/0"] }
  egress { from_port = 0; to_port = 0; protocol = "-1"; cidr_blocks = ["0.0.0.0/0"] }
}

resource "aws_security_group" "app_sg" {
  name = "sg-app"
  vpc_id = var.vpc_id
  ingress { from_port = 8080; to_port = 8080; protocol = "tcp"; security_groups = [aws_security_group.alb_sg.id] }
  egress { from_port = 0; to_port = 0; protocol = "-1"; cidr_blocks = ["0.0.0.0/0"] }
}

resource "aws_lb" "alb" {
  name = "prod-alb-${substr(md5(timestamp()),0,6)}"
  internal = false
  load_balancer_type = "application"
  security_groups = [aws_security_group.alb_sg.id]
  subnets = var.public_subnet_ids
}

resource "aws_lb_target_group" "app_tg" {
  name = "app-tg-${substr(md5(timestamp()),0,6)}"
  port = 8080
  protocol = "HTTP"
  vpc_id = var.vpc_id
  health_check { path = "/"; matcher = "200-399"; interval = 30; timeout = 5; healthy_threshold = 2; unhealthy_threshold = 2 }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb.arn
  port = 80
  protocol = "HTTP"
  default_action { type = "forward"; target_group_arn = aws_lb_target_group.app_tg.arn }
}

# Launch template for instances in private subnets
resource "aws_launch_template" "app_lt" {
  name_prefix = "app-lt-"
  image_id = data.aws_ami.amazon_linux.id
  instance_type = "t3.micro"
  iam_instance_profile { name = aws_iam_instance_profile.ec2_profile.name }
  key_name = var.key_pair != "" ? var.key_pair : null
  network_interfaces {
    associate_public_ip_address = false
    security_groups = [aws_security_group.app_sg.id]
  }
  user_data = base64encode(<<-EOF
              #!/bin/bash
              yum update -y
              yum install -y nginx
              cat > /usr/share/nginx/html/index.html <<'EOM'
              Hello from app instance $(curl -s http://169.254.169.254/latest/meta-data/local-ipv4)
              EOM
              systemctl enable --now nginx
              EOF
  )
  tag_specifications {
    resource_type = "instance"
    tags = { Name = "app-instance" }
  }
}

resource "aws_autoscaling_group" "app_asg" {
  name = "app-asg-${substr(md5(timestamp()),0,6)}"
  max_size = 3
  min_size = 1
  desired_capacity = 1
  vpc_zone_identifier = var.private_subnet_ids
  launch_template { id = aws_launch_template.app_lt.id; version = "$Latest" }
  target_group_arns = [aws_lb_target_group.app_tg.arn]
  health_check_type = "ELB"
  tag { key = "Name"; value = "app-asg-instance"; propagate_at_launch = true }
  lifecycle { create_before_destroy = true }
}

output "alb_dns_name" { value = aws_lb.alb.dns_name }
output "app_sg_id" { value = aws_security_group.app_sg.id }
