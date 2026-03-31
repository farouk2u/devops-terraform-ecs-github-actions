provider "aws" {
  region = "us-east-1"
  
}

########################
# VARIABLES
########################

variable "app_name" {
  default = "nestjs-app"
}

variable "image_url" {
  description = "ECR image URL pushed by GitHub Actions"
}

########################
# DEFAULT VPC
########################

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

########################
# SECURITY GROUP
########################

resource "aws_security_group" "ecs_sg" {
  name   = "ecs-health-sg"
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

########################
# ECR REPOSITORY
########################

resource "aws_ecr_repository" "repo" {
  name = var.app_name
}

########################
# ECS CLUSTER
########################

resource "aws_ecs_cluster" "cluster" {
  name = "${var.app_name}-cluster"
}

########################
# IAM ROLE (Required for ECS)
########################

resource "aws_iam_role" "ecs_task_execution_role" {
  
  name = "${var.app_name}-ecs-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution_policy" {
  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

########################
# TASK DEFINITION
########################

resource "aws_ecs_task_definition" "task" {
  family                   = var.app_name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"

  cpu    = "256"
  memory = "512"

  execution_role_arn = aws_iam_role.ecs_task_execution_role.arn

  container_definitions = jsonencode([
    {
      name  = var.app_name
      image = var.image_url

      portMappings = [
        {
          containerPort = 3000
          protocol      = "tcp"
        }
      ]
    }
  ])
}

########################
# ECS SERVICE
########################

resource "aws_ecs_service" "service" {
  name            = "${var.app_name}-service"
  cluster         = aws_ecs_cluster.cluster.id
  task_definition = aws_ecs_task_definition.task.arn
  launch_type     = "FARGATE"

  desired_count = 1

  network_configuration {
    subnets         = data.aws_subnets.default.ids
    security_groups = [aws_security_group.ecs_sg.id]
    assign_public_ip = true
  }
}

########################
# OUTPUT
########################

output "ecr_repository_url" {
  value = aws_ecr_repository.repo.repository_url
}