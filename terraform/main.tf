data "aws_ami" "latest_amazon_linux_2023" {
  owners      = ["amazon"]
  most_recent = true
  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

#VPC
resource "aws_vpc" "my_vpc" {
  cidr_block = var.vpc_cidr  # приватная сеть 10.0.0.0 - 10.0.255.255 (65,536 IP адресов)
  
  tags = {
    Name = "${var.project_name}-VPC"
    Environment = "${var.environment}"
  }
}

# Public subnets (A & B)
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.my_vpc.id
  cidr_block              = var.public_subnet_cidr_a
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags = { Name = "${var.project_name}-public-a" }
}
resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.my_vpc.id
  cidr_block              = var.public_subnet_cidr_b
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true
  tags = { Name = "${var.project_name}-public-b" }
}

#VPC Internet Gsteway
resource "aws_internet_gateway" "my_gw" {
  vpc_id = aws_vpc.my_vpc.id

  tags = {
    Name = "${var.project_name}-IGW"
    Environment = "${var.environment}"
  }  
}

# ========================================
# TEST AUTO SCALING GROUP
# ========================================

# Launch Template для тестовой группы
resource "aws_launch_template" "test_asg_lt" {
  name_prefix   = "${var.project_name}-test-"
  image_id      = data.aws_ami.latest_amazon_linux_2023.id
  instance_type = var.test_instance_type
  key_name      = var.key_name

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.test_asg_sg.id]
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size = 8
      volume_type = "gp3"
    }
  }

  # Теги для инстансов
  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "${var.project_name}-test-asg"
      Role        = "asg-test"
      Environment = var.environment
      ManagedBy   = "ASG"
    }
  }

  # Опционально: user_data для автоматической настройки
  user_data = base64encode(<<-EOF
    #!/bin/bash
    echo "Test ASG instance started at $(date)" > /tmp/asg-test.log
  EOF
  )
}

# Security Group для тестовой ASG
resource "aws_security_group" "test_asg_sg" {
  name        = "${var.project_name}-test-asg-sg"
  description = "Security group for test ASG instances"
  vpc_id      = aws_vpc.my_vpc.id

  # SSH доступ
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
    description = "SSH from my IP"
  }

  # HTTP для теста
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
    description = "HTTP from my IP"
  }

  # Весь исходящий трафик
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project_name}-test-asg-sg" }
}

# Auto Scaling Group
resource "aws_autoscaling_group" "test_asg" {
  name                = "${var.project_name}-test-asg"
  desired_capacity    = 2  # Для теста динамического inventory
  min_size            = var.min_size_instances
  max_size            = var.max_size_instances
  vpc_zone_identifier = [aws_subnet.public_a.id, aws_subnet.public_b.id]

  launch_template {
    id      = aws_launch_template.test_asg_lt.id
    version = "$Latest"
  }

  health_check_type         = "EC2"
  health_check_grace_period = 300

  # Теги самой ASG (не инстансов)
  tag {
    key                 = "Name"
    value               = "${var.project_name}-test-asg"
    propagate_at_launch = false
  }
}