variable "region" {
  type        = string
  description = "Región de AWS"
  default     = "us-east-1"
}

variable "project_name" {
  type        = string
  description = "Nombre del proyecto"
  default     = "pt15"
}

variable "instance_count" {
  type        = number
  description = "Define cuántas instancias se crean por subred"
  default     = 1
}

variable "subnet_count" {
  type        = number
  description = "Define cuántas subredes hay de cada tipo (privadas y públicas)"
  default     = 2
}

variable "instance_type" {
  type        = string
  description = "Tipo de instancia EC2"
  default     = "t3.micro"
}

variable "instance_ami" {
  type        = string
  description = "Cadena de texto representando la imagen de AWS (AMI)"
  default     = "ami-0c101f26f147fa7fd"
}

variable "create_s3_bucket" {
  type        = bool
  description = "Permite crear el bucket S3 de forma condicional"
  default     = false
}

variable "vpc_cidr" {
  type        = string
  description = "Red en notación CIDR para la VPC (10.0.0.0 con máscara 255.255.0.0)"
  default     = "10.0.0.0/16"
}

variable "my_ip" {
  type        = string
  description = "Red en notación CIDR desde la que se permite conexión SSH"
  default     = "0.0.0.0/0"
}