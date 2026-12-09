# Consultar las zonas de disponibilidad disponibles
data "aws_availability_zones" "available" {
  state = "available"
}

# Crear la VPC principal del proyecto con el CIDR indicado
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name    = "${var.project_name}-vpc"
    Project = var.project_name
  }
}

# Subredes públicas de forma dinámica según el subnet_count con IP pública automática
resource "aws_subnet" "public" {
  count                   = var.subnet_count
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]
  map_public_ip_on_launch = true

  tags = {
    Name    = "${var.project_name}-public-subnet-${count.index + 1}"
    Project = var.project_name
    Tier    = "public"
  }

  depends_on = [aws_vpc.main]
}

# Crea las subredes privadas de forma dinámica según subnet_count sin solapar rangos CIDR
resource "aws_subnet" "private" {
  count                   = var.subnet_count
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + var.subnet_count)
  availability_zone       = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]
  map_public_ip_on_launch = false

  tags = {
    Name    = "${var.project_name}-private-subnet-${count.index + 1}"
    Project = var.project_name
    Tier    = "private"
  }

  depends_on = [aws_vpc.main]
}

# Crea el Gateway para dar acceso a internet a la VPC
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name    = "${var.project_name}-igw"
    Project = var.project_name
  }

  depends_on = [aws_vpc.main]
}

# Crea la tabla de rutas pública con salida por defecto hacia el Internet Gateway
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name    = "${var.project_name}-public-rt"
    Project = var.project_name
  }

  depends_on = [aws_internet_gateway.igw]
}

# Asocia la tabla de rutas pública a cada subred pública
resource "aws_route_table_association" "public" {
  count          = var.subnet_count
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id

  depends_on = [aws_route_table.public, aws_subnet.public]
}

# Crea el Security Group con reglas para HTTP (80), SSH (my_ip), ICMP interno y todo el tráfico saliente
resource "aws_security_group" "main" {
  name        = "${var.project_name}-sg"
  description = "Security group per a les instancies del projecte ${var.project_name}"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP des de qualsevol IP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH nomes des de var.my_ip"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  ingress {
    description = "ICMP nomes des de la VPC"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    description = "Tot el transit sortint"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${var.project_name}-sg"
    Project = var.project_name
  }

  depends_on = [aws_vpc.main]
}

# Crea las instancias EC2 en las subredes públicas con IP pública asignada
resource "aws_instance" "public" {
  count                       = var.subnet_count * var.instance_count
  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public[floor(count.index / var.instance_count)].id
  vpc_security_group_ids      = [aws_security_group.main.id]
  associate_public_ip_address = true

  tags = {
    Name    = "${var.project_name}-public-ec2-${count.index + 1}"
    Project = var.project_name
    Role    = "public"
  }

  depends_on = [aws_route_table_association.public, aws_security_group.main]
}

# Crea las instancias EC2 en las subredes privadas sin IP pública
resource "aws_instance" "private" {
  count                       = var.subnet_count * var.instance_count
  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.private[floor(count.index / var.instance_count)].id
  vpc_security_group_ids      = [aws_security_group.main.id]
  associate_public_ip_address = false

  tags = {
    Name    = "${var.project_name}-private-ec2-${count.index + 1}"
    Project = var.project_name
    Role    = "private"
  }

  depends_on = [aws_subnet.private, aws_security_group.main]
}

# Crea el bucket S3 únicamente cuando create_s3_bucket es true, usando el nombre en minúsculas
resource "aws_s3_bucket" "project_bucket" {
  count  = var.create_s3_bucket ? 1 : 0
  bucket = "${lower(var.project_name)}-bucket-${var.region}"

  tags = {
    Name    = "${lower(var.project_name)}-bucket"
    Project = var.project_name
  }
}