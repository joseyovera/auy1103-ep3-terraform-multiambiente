# Evaluación Parcial 3 – Terraform I (AUY1103)

Jose Yovera · Infraestructura como Código I · Duoc UC ·
Desplegado en AWS Academy Learner Lab, región us-east-1 · Terraform 1.15.8

## 1. De qué se trata

En la evaluación anterior pasé a Terraform la plataforma del cliente. Ahora el cliente quiere operar esa misma plataforma en tres ambientes: desarrollo (dev), calidad (qa) y producción (prod). La condición es que exista **un solo código**. Al ejecutarlo solo se le indica el ambiente y la red, y todo lo demás lo decide el propio código: cuántos servidores levantar y de qué tamaño, si hay NAT, cómo se protege la base de datos, etc.

Para lograrlo usé dos herramientas de Terraform que no había usado tanto antes. Las **funciones** (`format`, `lookup`, `cidrsubnet`, `templatefile`, entre otras) calculan nombres, etiquetas y subredes, así no quedan escritos a mano. Las **condiciones** (`condición ? A : B`, `count`, `for ... if`) activan o desactivan partes de la infraestructura según el ambiente.

El proyecto se llama `kuntur-vientosur`: `kuntur` es el nombre de la empresa (cóndor en quechua) y `vientosur` el del proyecto.

La arquitectura es la misma de la EP2, sin la CDN, que en esta evaluación quedó fuera por las restricciones del laboratorio:

```
Internet ──► ALB web ──► EC2 sitio estático (Nginx, muestra el ambiente)
         └─► ALB api ──► EC2 backends Docker (2 en dev, 3 en qa, 4 en prod) ──► RDS MySQL
```

Todo vive dentro de una VPC creada con el módulo público `terraform-aws-modules/vpc/aws`. Las piezas que aparecen o cambian según el ambiente son el NAT Gateway, la cantidad de backends, las subredes privadas, la regla de SSH y la protección de la base de datos.

Solo dev se desplegó de verdad en el Learner Lab. Qa y prod se demostraron con `terraform plan`, como pide la pauta.

## 2. Archivos del proyecto

```
EP3/
├── terraform.tf          versiones de Terraform y de los providers (aws, random, http)
├── providers.tf          provider AWS con default_tags
├── variables.tf          variables de entrada con sus validaciones
├── locals.tf             nombres, etiquetas, mapa por ambiente, red y user_data
├── data.tf               zonas, AMI de Ubuntu (con postcondition) e IP pública
├── vpc.tf                módulo VPC del registro público
├── alb.tf                los dos balanceadores (for_each) con su precondition
├── servidores.tf         módulo local usado dos veces y registro en los target groups
├── rds.tf                base de datos MySQL y su protección por ambiente
├── outputs.tf            salidas que cambian según el ambiente
├── dev.tfvars            ambiente y red de dev
├── qa.tfvars             ambiente y red de qa
├── prod.tfvars           ambiente y red de prod
├── templates/            plantillas del user_data (sitio estático y backends)
├── modules/servidor/     módulo local propio (main, variables y outputs)
├── salidas/              planes, sesión de console, state list, output y show
├── evidencias/           capturas numeradas
├── .terraform.lock.hcl   versiones exactas de los providers
└── .gitignore            deja fuera el estado, los planes y la carpeta .terraform
```

Cada `.tfvars` tiene solo dos líneas, por ejemplo en `prod.tfvars`:

```hcl
environment = "prod"
vpc_cidr    = "10.2.0.0/16"
```

No aparece ningún tipo de instancia ni cantidad de servidores. Todo eso sale del código.

## 3. Cómo se ejecuta

**Preparación.** Se necesitan Terraform 1.9 o superior, AWS CLI v2 y las credenciales del Learner Lab (AWS Details → AWS CLI) pegadas en `~/.aws/credentials`. Luego, dentro de la carpeta:

```powershell
terraform init
terraform validate
```

**Ambientes separados con workspaces.** Cada ambiente tiene su propio workspace, así el estado de dev nunca se mezcla con el de prod. Es como tener una libreta distinta para cada edificio:

```powershell
terraform workspace new dev
terraform workspace new qa
terraform workspace new prod
```

**Desplegar dev:**

```powershell
terraform workspace select dev
terraform plan -var-file="dev.tfvars" -out="dev.tfplan"
terraform apply "dev.tfplan"
```

**Ver qa y prod sin crearlos:**

```powershell
terraform workspace select prod
terraform plan -var-file="prod.tfvars"
```

Si alguien se equivoca y usa la hoja de un ambiente estando en el workspace de otro (por ejemplo, `qa.tfvars` en el workspace dev), Terraform se detiene antes de tocar AWS. Lo explico en la sección 7.

**Borrar todo al terminar:**

```powershell
terraform destroy -var-file="dev.tfvars"
```

## 4. Nombres y etiquetas

Todos los recursos llevan un prefijo que arma el código con el nombre de la empresa, el proyecto y el ambiente:

```hcl
prefijo = replace(lower(trimspace(format("%s-%s-%s", var.empresa, var.proyecto, var.environment))), " ", "-")
```

Se lee de adentro hacia afuera. `format()` une las tres palabras con guiones, `trimspace()` quita espacios en los extremos, `lower()` pasa todo a minúsculas y `replace()` cambia cualquier espacio que quede por un guion. El resultado es `kuntur-vientosur-dev`, `kuntur-vientosur-qa` o `kuntur-vientosur-prod`.

AWS no acepta nombres de más de 32 caracteres en los balanceadores ni en los target groups. Por eso esos nombres pasan además por `substr(..., 0, 32)`, y por `trim(..., "-")` para que nunca terminen en guion después del corte. El nombre más largo del proyecto es `kuntur-vientosur-prod-api-tg`, con 28 caracteres.

Las etiquetas comunes se aplican a todos los recursos de una sola vez con `default_tags` en el provider. Se arman con `merge()`:

```
Environment = "DEV"           (upper)
Owner       = "Jose Yovera"   (title + join de la lista de integrantes)
Project     = "kuntur-vientosur"
Asignatura  = "AUY1103"
```

La página del sitio estático se genera con `templatefile()` a partir de `templates/estatico.sh.tftpl`. La plantilla tiene espacios como `${ambiente}` que Terraform rellena, así que la misma plantilla produce una página que dice "Ambiente: DEV", "QA" o "PROD", y lista a los integrantes con mayúscula inicial (captura 02).

## 5. Un solo código para tres ambientes

La matriz de la compañía está escrita en `locals.tf` como un mapa con una "ficha" por ambiente (`local.config`). El código toma la ficha del ambiente elegido y saca cada valor con `lookup()`, siempre con un valor por defecto. Lo que es verdadero o falso (NAT, Multi-AZ, protección) se decide con condiciones sobre `local.es_prod`, que vale `true` solo en prod.

| Parámetro                    | dev                     | qa       | prod     | Cómo se obtiene                                        |
| ---------------------------- | ----------------------- | -------- | -------- | ------------------------------------------------------ |
| Backends Docker              | 2                       | 3        | 4        | `lookup(local.cfg, "backends", 2)`                     |
| Tipo de instancia            | t3.micro                | t3.micro | t3.small | `lookup(local.cfg, "instance_type", "t3.micro")`       |
| Zonas                        | 2                       | 2        | 3        | `coalesce()` + `lookup()`, luego `slice()`             |
| NAT Gateway                  | No                      | No       | Sí, uno  | `enable_nat_gateway = local.es_prod`                   |
| Servidores en subred privada | No                      | No       | Sí       | `local.es_prod ? private_subnets : public_subnets`     |
| RDS Multi-AZ                 | No                      | No       | Sí       | `local.es_prod ? true : false`                         |
| Backups de RDS (días)        | 1                       | 3        | 7        | `lookup(local.cfg, "retencion_backups", 1)`            |
| Snapshot final               | según `conservar_datos` | Sí       | Sí       | `!(var.environment != "dev" \|\| var.conservar_datos)` |
| deletion_protection          | false                   | false    | true     | `local.es_prod ? true : false`                         |
| Regla SSH (puerto 22)        | Sí                      | No       | No       | `dynamic` con `for ... if contains(...)`               |
| **Recursos en el plan**      | **38**                  | **40**   | **56**   | `terraform plan` (carpeta `salidas`)                   |

**Cómo funciona la regla SSH.** Cada regla del security group trae una lista `ambientes`. La de SSH dice `["dev"]`. Dentro del módulo, el bloque `dynamic` recorre solo las reglas cuyo `ambientes` contiene el ambiente actual:

```hcl
for_each = { for clave, regla in var.reglas_ingress : clave => regla if contains(regla.ambientes, var.ambiente) }
```

En la sesión de console se ve que en dev quedan dos reglas (80 y 22) y en qa solo una (80).

**Recursos que aparecen o desaparecen.** El grupo de subredes alternativo de RDS usa `count = var.crear_subred_datos ? 0 : 1`: si existen subredes de datos, ese recurso no se crea. Los outputs también se adaptan al ambiente. En dev muestran "NAT deshabilitado en dev"; en prod, el ID del NAT. Para no depender de `[0]`, que fallaría cuando la lista está vacía, uso `one()`.

**Diferencias entre los planes.** Qa tiene 2 recursos más que dev: el tercer backend y su registro en el target group. También pierde la regla SSH, pero eso no cambia la cantidad, porque la regla vive dentro del security group. Prod tiene 18 más que dev. Vienen de la tercera zona (una subred pública y una de datos, con sus asociaciones), las tres subredes privadas con su tabla de rutas, el NAT con su IP elástica y su ruta, y los dos backends adicionales con sus registros. En el plan de prod se ve `multi_az = true`, `deletion_protection = true`, `skip_final_snapshot = false` y `instance_type = "t3.small"` en las cinco instancias.

## 6. La red

Las zonas no están escritas a mano. `data "aws_availability_zones"` le pregunta a AWS cuáles hay, y `slice()` toma las primeras 2 o 3 según el ambiente. Si se quiere forzar otra cantidad, basta con pasar `cantidad_zonas` y `coalesce()` le da prioridad sobre el valor del ambiente.

Las subredes se calculan con `cidrsubnet()` a partir del CIDR de la VPC. Pensando la VPC como una pizza: `cidrsubnet(var.vpc_cidr, 4, n)` la corta en 16 porciones iguales y entrega la porción `n`. Las públicas usan las porciones 0, 1 y 2, las privadas (solo prod) la 4, 5 y 6, y las de datos la 8, 9 y 10. Así nunca se pisan. En dev, con `10.0.0.0/16`, quedan:

```
públicas: 10.0.0.0/20, 10.0.16.0/20
datos:    10.0.128.0/20, 10.0.144.0/20
```

Las subredes de datos solo se crean si `crear_subred_datos` es true. Tienen ruta al Internet Gateway para poder conectarse a la base desde DBeaver.

En prod los servidores quedan en subredes privadas, sin IP pública, y salen a internet por el NAT. En dev y qa quedan en subredes públicas, porque en el laboratorio no hay NAT y sin salida a internet no podrían instalar Nginx ni Docker. Esta separación salió de una incidencia: al principio prod tenía NAT pero no subredes privadas, y el plan fallaba (incidencia 1 de la bitácora).

## 7. Validaciones y salvaguardas

Las variables tienen cinco validaciones, que revisan los datos antes de que Terraform toque AWS:

- `environment` debe ser dev, qa o prod (`contains`).
- `empresa` y `proyecto` deben tener entre 3 y 12 caracteres, en minúsculas y empezando con letra (`can` + `regex`).
- `vpc_cidr` debe ser un CIDR real (`can(cidrhost(...))`) y estar entre /16 y /20 (`split` + `tonumber`).
- `cantidad_zonas`, si se indica, debe ser 2 o 3.

Además hay dos preconditions y una postcondition:

- En los ALB, el workspace debe coincidir con `var.environment`. Lo probé pasando `qa.tfvars` en el workspace dev, y Terraform se detuvo (captura 21).
- En las instancias, prod no puede usar tipos `.micro`.
- En la AMI, después de consultarla se revisa que sea `x86_64`, porque las instancias t3 solo funcionan con esa arquitectura.

También probé la validación del CIDR con `10.0.0/16`, y se rechazó con el mensaje esperado (captura 20).

### Por qué no usé `prevent_destroy`

La idea natural para proteger la base de prod sería `lifecycle { prevent_destroy = local.es_prod }`, pero Terraform no lo permite. Los bloques `lifecycle` se leen al principio, cuando Terraform todavía está armando el plan y no ha calculado ninguna variable ni ningún local. Por eso `prevent_destroy` solo acepta un `true` o un `false` escrito directamente, y si se le pasa una variable da el error "Variables not allowed". Si lo dejara en `true` fijo, tampoco serviría, porque bloquearía el `destroy` de dev, que necesito para el laboratorio.

Lo reemplacé con `deletion_protection = local.es_prod ? true : false` en el RDS. Esa protección la aplica AWS, no Terraform, y como es un atributo normal sí acepta condiciones. En prod nadie puede borrar la base, ni desde Terraform ni desde la consola, sin desactivarla primero. En dev queda en `false`, y el destroy funciona normal. Se complementa con el snapshot final obligatorio en qa y prod.

## 8. Persistencia de los datos

El ciclo completo se hizo en dev, sin pasos manuales en la consola de AWS:

1. Desplegué dev con `-var="conservar_datos=true"`. Esto es importante: el `destroy` obedece a lo que quedó guardado en el estado al crear la base, no a lo que uno escriba en ese momento. Si la base se hubiera creado con `conservar_datos = false`, el destroy la habría borrado sin foto aunque después le pasara `true`.
2. Desde DBeaver creé la tabla `clientes` e inserté el registro "Dato que debe sobrevivir" (captura 10).
3. Ejecuté `terraform destroy` con `conservar_datos=true`. Antes de borrar la base, AWS tomó el snapshot `kuntur-vientosur-dev-final-cf76ca` (capturas 11 y 12).
4. Volví a desplegar con `-var="snapshot_restauracion=kuntur-vientosur-dev-final-cf76ca"`. Si la variable es `null`, la base nace vacía; si trae un nombre, nace desde ese snapshot.
5. En DBeaver el registro seguía ahí, con la misma hora de creación del insert original (captura 13).

El nombre del snapshot lleva un sufijo de `random_id` que cambia cada vez que se crea la base. Así nunca se repite, sin usar `timestamp()`, que la pauta prohíbe porque cambia en cada plan.

## 9. Qué pasa al cambiar la red de dev

Hice dos planes sobre dev ya desplegado, sin aplicarlos. Las salidas están en `salidas/`.

**Pasar de 2 a 3 zonas** (`cantidad_zonas=3`) dio `4 to add, 3 to change, 0 to destroy`. Se crean la tercera subred pública, la tercera de datos y sus dos asociaciones a las tablas de rutas. Los dos ALB y el grupo de subredes de RDS se modifican en el mismo lugar (`~`), porque solo se les agrega una subred a su lista y AWS permite hacerlo sin recrearlos. No se reemplaza nada: las subredes existentes conservan su CIDR, porque `cidrsubnet()` usa la posición de cada zona y las zonas 0 y 1 siguen en las mismas porciones. Los servidores tampoco se mueven (captura 14).

**Cambiar el CIDR de la VPC** (`vpc_cidr=10.5.0.0/16`) dio `29 to add, 7 to change, 29 to destroy`. En AWS el rango de una VPC no se puede cambiar, así que hay que borrarla y crear otra (`-/+`). Eso provoca un efecto dominó: todo lo que depende de la VPC también se reemplaza (subredes, tablas de rutas, security groups, target groups y las instancias que viven en esas subredes). Los ALB y la base de datos aparecen con `~`, porque pueden cambiar de subred y de security group sin destruirse (captura 15).

La conclusión es que agregar zonas es un cambio liviano y seguro, mientras que cambiar el CIDR significa reconstruir casi toda la plataforma. En un ambiente real habría que planificarlo con mucho cuidado.

## 10. Módulo local `modules/servidor`

Crea un security group y una o más instancias EC2 repartidas entre las subredes que recibe. Lo uso dos veces: una para el sitio estático (1 instancia) y otra para los backends (la cantidad sale del mapa por ambiente).

**Entradas:** `nombre`, `ambiente`, `cantidad` (por defecto 1), `ami_id`, `instance_type`, `vpc_id`, `subnet_ids`, `ip_publica` (por defecto true), `user_data`, `reglas_ingress` y `tags`. Cada regla de `reglas_ingress` indica el puerto, una descripción, el origen (otro security group o un rango de IPs) y, opcionalmente, en qué ambientes existe.

**Salidas:** `instance_ids`, `private_ips`, `public_ips` y `security_group_id`.

Por dentro, las reglas se generan con un bloque `dynamic` que filtra por ambiente, y las instancias se reparten entre las subredes con `element()`, que vuelve al inicio de la lista cuando se acaba. Sus nombres se numeran con dos dígitos usando `format("%s-%02d", ...)`: `backend-01`, `backend-02`, etc. Tiene además la precondition que impide instancias micro en prod.

Así se llama para los backends. Todo lo que recibe viene calculado:

```hcl
module "backends" {
  source = "./modules/servidor"

  nombre         = "${local.prefijo}-backend"
  ambiente       = var.environment
  cantidad       = local.cantidad_backends
  ami_id         = data.aws_ami.ubuntu.id
  instance_type  = local.tipo_instancia
  vpc_id         = module.vpc.vpc_id
  subnet_ids     = local.es_prod ? module.vpc.private_subnets : module.vpc.public_subnets
  ip_publica     = !local.es_prod
  user_data      = local.user_data_backend
  reglas_ingress = local.reglas_backend
}
```

`count` lo usé para las instancias, porque son copias iguales y solo importa cuántas hay. `for_each` lo usé para los ALB y los registros en los target groups, porque cada uno tiene identidad propia (`web`, `api`, `web-0`, `api-1`) y si se quita uno los demás no se mueven.

## 11. Funciones utilizadas

| Función        | Archivo y línea                                     | Para qué la usé                                                  |
| -------------- | --------------------------------------------------- | ---------------------------------------------------------------- |
| `format`       | locals.tf:4                                         | Unir empresa, proyecto y ambiente en el prefijo                  |
| `lower`        | locals.tf:4                                         | Prefijo siempre en minúsculas                                    |
| `replace`      | locals.tf:4                                         | Cambiar espacios por guiones en el prefijo                       |
| `trimspace`    | locals.tf:4 · servidores.tf:3                       | Quitar espacios del prefijo y el salto de línea de la IP pública |
| `upper`        | locals.tf:8 · locals.tf:70                          | Etiqueta Environment y ambiente en la página web                 |
| `title`        | locals.tf:14 · locals.tf:72                         | Nombres de integrantes con mayúscula inicial                     |
| `join`         | locals.tf:14 · outputs.tf:28                        | Unir la lista de integrantes y mostrar las subredes de datos     |
| `substr`       | alb.tf:8-9                                          | Limitar a 32 caracteres los nombres de ALB y target groups       |
| `trim`         | alb.tf:8-9                                          | Evitar que esos nombres terminen en guion                        |
| `merge`        | locals.tf:13 · servidores.tf:66                     | Juntar las etiquetas y los destinos de los target groups         |
| `lookup`       | locals.tf:43-48                                     | Leer cada valor del mapa por ambiente, con valor por defecto     |
| `coalesce`     | locals.tf:48                                        | Usar `cantidad_zonas` si viene, o el valor del ambiente si no    |
| `slice`        | locals.tf:54                                        | Elegir las primeras 2 o 3 zonas disponibles                      |
| `contains`     | variables.tf:12 · modules/servidor/main.tf:8        | Validar el ambiente y filtrar la regla SSH                       |
| `element`      | modules/servidor/main.tf:36                         | Repartir las instancias entre las subredes                       |
| `one`          | rds.tf:69 · outputs.tf:33                           | Tomar un único elemento sin riesgo de error de índice            |
| `cidrsubnet`   | locals.tf:57 · locals.tf:60 · locals.tf:63          | Calcular las subredes públicas, de datos y privadas              |
| `cidrhost`     | variables.tf:50                                     | Comprobar que el CIDR de la VPC sea válido                       |
| `templatefile` | locals.tf:68 · locals.tf:75                         | Generar el user_data del sitio estático y de los backends        |
| `can`          | variables.tf:23 · variables.tf:34 · variables.tf:50 | Convertir un error en verdadero/falso dentro de las validaciones |
| `regex`        | variables.tf:23 · variables.tf:34                   | Revisar el formato de empresa y proyecto                         |
| `tonumber`     | variables.tf:50                                     | Leer el número después de la barra del CIDR                      |
| `try`          | variables.tf:50                                     | Devolver false si el CIDR no se puede leer                       |

En total son 9 funciones de cadenas, 7 de colecciones, 2 de red, 1 de plantillas y 4 de tipos y validación. No usé `timestamp()` ni `uuid()` en ningún nombre ni etiqueta.

## 12. Evidencias

Las capturas están en `evidencias/` con el formato `captura NN - descripcion`:

01 init con providers fijados · 02 sitio estático en DEV · 03 y 04 balanceo entre los dos backends · 05 conexión a RDS desde DBeaver · 06 registro de prueba · 07 error de `element()` en el plan de prod · 08 plan de dev sin cambios (idempotencia) · 09 sesión de terraform console · 10 registro antes del destroy · 11 destroy con snapshot · 12 snapshot disponible · 13 registro recuperado · 14 plan con 3 zonas · 15 plan con cambio de CIDR · 16 y 17 error de `lookup()` y su diagnóstico · 18 y 19 error de `cidrsubnet()` y su diagnóstico · 20 validación del CIDR · 21 precondition del workspace · 22 plan final sin cambios · 23 destroy final.

En `salidas/` están los planes de qa y prod, los dos planes del cambio de red, la sesión de console (`sesion_console.txt`) y lo que devolvieron `terraform state list`, `terraform output` y `terraform show -no-color`. Las incidencias están detalladas en la bitácora en PDF.

No se entregan las credenciales de AWS ni el archivo `terraform.tfstate`, porque el estado guarda la contraseña de la base en texto plano. La contraseña la genera `random_password` y solo sale como output sensible.
