data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ami" "ubuntu" {
  count = var.ubuntu_ami_id == null ? 1 : 0

  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  ami_id = var.ubuntu_ami_id != null ? var.ubuntu_ami_id : data.aws_ami.ubuntu[0].id
  common_tags = {
    Project   = var.project_name
    ManagedBy = "Terraform"
  }
}

data "aws_region" "current" {}

data "aws_caller_identity" "current" {}

# ---------------------------------------------------------------------------
# Database password
#
# Stored as an SSM SecureString (encrypted with the AWS managed aws/ssm key).
# value_wo is write-only and db_password is ephemeral, so the password never
# appears in the plan, the Terraform state, or EC2 user data. The instance reads
# it at boot through its IAM role.
# ---------------------------------------------------------------------------
resource "aws_ssm_parameter" "db_password" {
  name             = "/${var.project_name}/db-password"
  description      = "Zabbix PostgreSQL password for ${var.project_name}"
  type             = "SecureString"
  value_wo         = var.db_password
  value_wo_version = var.db_password_version

  tags = local.common_tags
}

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "read_db_password" {
  statement {
    sid       = "ReadDbPassword"
    actions   = ["ssm:GetParameter"]
    resources = [aws_ssm_parameter.db_password.arn]
  }

  statement {
    sid       = "DecryptViaSsm"
    actions   = ["kms:Decrypt"]
    resources = ["arn:aws:kms:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:key/*"]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["ssm.${data.aws_region.current.region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "monitoring" {
  name               = "${var.project_name}-host"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json

  tags = local.common_tags
}

resource "aws_iam_role_policy" "read_db_password" {
  name   = "read-db-password"
  role   = aws_iam_role.monitoring.id
  policy = data.aws_iam_policy_document.read_db_password.json
}

resource "aws_iam_instance_profile" "monitoring" {
  name = "${var.project_name}-host"
  role = aws_iam_role.monitoring.name

  tags = local.common_tags
}

resource "aws_vpc" "main" {
  cidr_block           = "10.42.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(local.common_tags, { Name = "${var.project_name}-vpc" })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.common_tags, { Name = "${var.project_name}-igw" })
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.42.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = merge(local.common_tags, { Name = "${var.project_name}-public" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(local.common_tags, { Name = "${var.project_name}-public" })
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "host" {
  name        = "${var.project_name}-sg"
  description = "Network access for the Zabbix Docker host"
  vpc_id      = aws_vpc.main.id

  dynamic "ingress" {
    for_each = var.ssh_key_name == null ? [] : [1]

    content {
      description = "SSH administration"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [var.admin_cidr]
    }
  }

  ingress {
    description = "Zabbix web UI"
    from_port   = 8180
    to_port     = 8180
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  ingress {
    description = "Zabbix server"
    from_port   = 10051
    to_port     = 10051
    protocol    = "tcp"
    cidr_blocks = [var.zabbix_server_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, { Name = "${var.project_name}-sg" })
}

resource "aws_instance" "monitoring" {
  ami                         = local.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.host.id]
  key_name                    = var.ssh_key_name
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.monitoring.name

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    aws_cli_image  = var.aws_cli_image
    aws_region     = data.aws_region.current.region
    db_param_name  = aws_ssm_parameter.db_password.name
    project_name   = var.project_name
    repository_ref = var.repository_ref
    repository_url = var.repository_url
  })

  # Require IMDSv2 with a hop limit of 1, so containers on the default bridge
  # network cannot use the instance role or read instance metadata.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 30
    encrypted             = true
    delete_on_termination = true
  }

  tags = merge(local.common_tags, { Name = var.project_name })

  # The role policy must exist before boot, or the first password fetch is denied.
  depends_on = [aws_iam_role_policy.read_db_password]
}
