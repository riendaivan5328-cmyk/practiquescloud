# Práctica 1.5: Infraestructura en AWS con Terraform (VPC, subredes públicas/privadas, EC2 y S3 condicional)

En esta práctica he automatizado el despliegue de una infraestructura en AWS usando Terraform y la región `us-east-1`. A diferencia de la práctica anterior, aquí **todo es parametrizable con variables** y los recursos se generan dinámicamente con `count`, de manera que cambiando un solo valor (por ejemplo `subnet_count`) la infraestructura crece o decrece sola.

## Estructura de ficheros

```
📁 pt-1-5
├── 📁 assets          # Capturas de pantalla
├── 📄 README.md       # Esta explicación
├── 📄 provider.tf     # Proveedor AWS y versiones
├── 📄 variables.tf    # Variables del proyecto
├── 📄 main.tf         # Recursos (VPC, subredes, IGW, SG, EC2, S3)
└── 📄 outputs.tf      # Valores que se muestran al terminar el despliegue
```

## Componentes de la práctica

### `provider.tf`
- Exijo Terraform `>= 1.5.0` y el proveedor `hashicorp/aws` en versión `~> 5.0`.
- El bloque `provider "aws"` usa `region = var.region`, así la región no está escrita a mano en ningún sitio.

### `variables.tf`

| Variable | Tipo | Valor por defecto | Para qué sirve |
|---|---|---|---|
| `region` | string | `us-east-1` | Región de AWS |
| `project_name` | string | `pt15` | Nombre del proyecto (se usa en nombres y tags) |
| `instance_count` | number | `1` | Instancias que se crean **por subred** |
| `subnet_count` | number | `2` | Subredes de **cada tipo** (públicas y privadas) |
| `instance_type` | string | `t3.micro` | Tipo de instancia EC2 |
| `instance_ami` | string | `ami-0c101f26f147fa7fd` | AMI (imagen) de las instancias |
| `create_s3_bucket` | bool | `false` | Si es `true`, se crea el bucket S3 |
| `vpc_cidr` | string | `10.0.0.0/16` | Rango de la VPC |
| `my_ip` | string | `0.0.0.0/0` | Red desde la que se permite SSH |

> **Nota sobre `create_s3_bucket`:** he dejado esta variable en `false` por defecto porque, al activarla, me da error al aplicar el despliegue. El código del bucket está implementado con su condicional (`count = var.create_s3_bucket ? 1 : 0`) y el output está protegido para que no falle cuando no existe, pero para poder entregar una infraestructura que se despliegue sin errores la mantengo desactivada.

### `main.tf`

- **Zonas de disponibilidad (`data "aws_availability_zones"`):** consulto a AWS qué zonas hay disponibles en la región (`us-east-1a`, `us-east-1b`...). Así no hace falta escribirlas a mano.
- **VPC:** red privada con el CIDR de `var.vpc_cidr` (`10.0.0.0/16`) y con DNS y hostnames activados.
- **Subredes públicas (`aws_subnet.public`):**
  - Se crean con `count = var.subnet_count`.
  - El CIDR se calcula con `cidrsubnet(var.vpc_cidr, 8, count.index)`, que corta la VPC en bloques `/24`.
  - La zona de disponibilidad se asigna con `count.index % número_de_zonas`, de modo que las subredes se reparten entre zonas.
  - Tienen `map_public_ip_on_launch = true`.
- **Subredes privadas (`aws_subnet.private`):**
  - Mismo sistema, pero el CIDR es `cidrsubnet(var.vpc_cidr, 8, count.index + var.subnet_count)`. Este desplazamiento hace que **los rangos nunca se solapen** con los de las públicas.
  - Tienen `map_public_ip_on_launch = false`.
- **Internet Gateway (`aws_internet_gateway.igw`):** da salida a Internet a la VPC.
- **Tabla de rutas pública:** contiene la ruta `0.0.0.0/0` hacia el IGW y se asocia con `aws_route_table_association` a **cada subred pública**. Las privadas no tienen esta ruta, por lo tanto no son accesibles desde Internet.
- **Security Group (`aws_security_group.main`):**
  - Entrada **HTTP (80)** desde cualquier IP (`0.0.0.0/0`).
  - Entrada **SSH (22)** solo desde `var.my_ip`.
  - Entrada **ICMP** (ping) solo desde la propia VPC (`var.vpc_cidr`).
  - Salida **libre** hacia cualquier destino (protocolo `-1`).
- **Instancias públicas (`aws_instance.public`):**
  - `count = var.subnet_count * var.instance_count`.
  - La subred se elige con `floor(count.index / var.instance_count)`, que reparte `instance_count` instancias en cada subred pública.
  - Con `associate_public_ip_address = true`.
- **Instancias privadas (`aws_instance.private`):** igual que las públicas pero en las subredes privadas y con `associate_public_ip_address = false`.
- **Bucket S3 condicional (`aws_s3_bucket.project_bucket`):** usa `count = var.create_s3_bucket ? 1 : 0`. Si la variable es `false`, el recurso no existe; si es `true`, se crea con el nombre `<project_name en minúsculas>-bucket-<región>` (ej: `pt15-bucket-us-east-1`). Como se explica arriba, por defecto lo dejo desactivado.

Todos los recursos llevan **tags** con `Project = var.project_name`, y los que lo necesitan usan `depends_on` para garantizar el orden de creación (por ejemplo, las instancias públicas esperan a que la tabla de rutas esté asociada).

### `outputs.tf`

| Output | Contenido |
|---|---|
| `public_instance_ids` | IDs de las instancias públicas |
| `private_instance_ids` | IDs de las instancias privadas |
| `public_instance_public_ips` | IPs públicas de las instancias públicas |
| `public_instance_private_ips` | IPs privadas de las instancias públicas |
| `private_instance_private_ips` | IPs privadas de las instancias privadas |
| `s3_bucket_name` | Nombre del bucket, o `null` si no se ha creado |

El output del bucket usa `var.create_s3_bucket ? aws_s3_bucket.project_bucket[0].bucket : null` porque, si el bucket no existe, acceder a `[0]` daría error.

## Cómo funciona con los valores por defecto

Con `subnet_count = 2` e `instance_count = 1` se despliega:

| Recurso | Cantidad | Detalle |
|---|---|---|
| Subredes públicas | 2 | `10.0.0.0/24` (us-east-1a) y `10.0.1.0/24` (us-east-1b) |
| Subredes privadas | 2 | `10.0.2.0/24` (us-east-1a) y `10.0.3.0/24` (us-east-1b) |
| Instancias públicas | 2 | Una por subred pública, con IP pública |
| Instancias privadas | 2 | Una por subred privada, sin IP pública |
| Bucket S3 | 0 | `create_s3_bucket = false` |

Si pusiera `subnet_count = 3` e `instance_count = 2` tendría 3 subredes de cada tipo y 6 instancias públicas + 6 privadas, sin tocar `main.tf`.

## Ejecución

```bash
terraform init
terraform validate
terraform plan
terraform apply -auto-approve
```

### Y para destruir toda la infraestructura

```bash
terraform destroy -auto-approve
```