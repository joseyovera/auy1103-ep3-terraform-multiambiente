# Zonas disponibles en la region (despues elegimos cuantas con slice)
data "aws_availability_zones" "disponibles" {
  state = "available"
}

# Ubuntu 24.04 oficial de Canonical
data "aws_ami" "ubuntu" {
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

  lifecycle {
    postcondition {
      condition     = self.architecture == "x86_64"
      error_message = "La AMI obtenida debe ser x86_64 para funcionar con instancias t3."
    }
  }
}

# Mi IP publica, para la regla SSH de dev y el acceso a RDS desde DBeaver
data "http" "mi_ip" {
  url = "https://checkip.amazonaws.com"
}
