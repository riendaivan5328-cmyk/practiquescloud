output "public_instance_ids" {
  description = "IDs de las instancias EC2 públicas"
  value       = aws_instance.public[*].id
}

output "private_instance_ids" {
  description = "IDs de las instancias EC2 privadas"
  value       = aws_instance.private[*].id
}

output "public_instance_public_ips" {
  description = "Direcciones IP públicas de las instancias EC2 públicas"
  value       = aws_instance.public[*].public_ip
}

output "public_instance_private_ips" {
  description = "Direcciones IP privadas de las instancias EC2 públicas"
  value       = aws_instance.public[*].private_ip
}

output "private_instance_private_ips" {
  description = "Direcciones IP privadas de las instancias EC2 privadas"
  value       = aws_instance.private[*].private_ip
}

output "s3_bucket_name" {
  description = "Nombre del bucket S3 si se ha creado"
  value       = var.create_s3_bucket ? aws_s3_bucket.project_bucket[0].bucket : null
}
