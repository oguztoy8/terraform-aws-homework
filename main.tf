# =========================================================
# AWS PROVIDER BLOĞU
# Terraform'un AWS hesabına hangi region ve hangi CLI profile ile bağlanacağını belirtir.
# Bu blok olmadan Terraform AWS API'lerine bağlanamaz.
# =========================================================
provider "aws" {        # AWS provider bloğunu başlatır.
  region  = "eu-west-1" # AWS regionunu belirtir. Örn: "us-east-1", "eu-west-1" vb.
  profile = "terraform" # Local AWS CLI içinde tanımlı profile adı. ~/.aws/credentials içindeki [terraform] profilini kullanır.
}




# =========================================================
# [ÖDEV - GÖREV 1] ADMIN CIDR DEĞİŞKENİ
# SSH erişimine izin verilecek tek IP adresini tutar.
# Değer kodun içine yazılmaz, terraform.tfvars dosyasından okunur.
# Örn: admin_cidr = "85.100.20.15/32"  (/32 = sadece tek bir IP)
# =========================================================
variable "admin_cidr" {
  description = "SSH (22) erişimine izin verilecek public IP adresi, CIDR formatında (x.x.x.x/32)"
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0" # Geçerli bir CIDR olmalı ve tüm internet olmamalı.
    error_message = "admin_cidr geçerli bir CIDR olmalı (örn: 85.100.20.15/32) ve 0.0.0.0/0 olamaz."
  }
}




# =========================================================
# VPC OLUŞTURMA
# AWS içinde izole bir network alanı oluşturur.
# Tüm subnet, EC2, route table ve security group yapıları bu VPC içinde çalışır.
# =========================================================
resource "aws_vpc" "main" {            # Terraform'da aws_vpc tipinde main isimli bir VPC kaynağı oluşturur.
  cidr_block           = "10.0.0.0/16" # VPC'nin IP aralığıdır. 10.0.0.0 - 10.0.255.255 arası IP üretilebilir.
  enable_dns_support   = true          # VPC içinde DNS çözümlemesini aktif eder.
  enable_dns_hostnames = true          # VPC içindeki EC2 instance'larının DNS hostname almasını sağlar.

  tags = {                      # AWS Console'da kaynakları isimlendirmek için tag bloğu.
    Name = "main-terraform-vpc" # VPC'nin AWS Console'da görünen adıdır.
  }
}



# =========================================================
# AVAILABILITY ZONE BİLGİSİ ÇEKME
# Seçilen region içindeki aktif Availability Zone listesini AWS'ten okur.
# Örneğin eu-west-1a, eu-west-1b, eu-west-1c gibi.
# =========================================================
data "aws_availability_zones" "available" {} # AWS'teki kullanılabilir AZ listesini çeker. Yeni kaynak oluşturmaz, sadece veri okur.



# =========================================================
# PUBLIC SUBNET OLUŞTURMA
# count = 3 olduğu için 3 adet subnet oluşturur.
# Bu subnetler public subnet olarak tasarlanmıştır çünkü instance'lara public IP atanır.
# =========================================================
resource "aws_subnet" "public" { # aws_subnet tipinde public isimli subnet kaynağı oluşturur.
  count      = 3                 # Bu resource bloğundan 3 adet subnet oluşturulacağını belirtir.
  vpc_id     = aws_vpc.main.id   # Subnetlerin hangi VPC içinde oluşturulacağını belirtir.
  cidr_block = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index)

  # aws_subnet.public[0]
  # aws_subnet.public[1]
  # aws_subnet.public[2]

  # cidrsubnet              :           VPC CIDR bloğundan daha küçük subnet CIDR blokları üretir.
  # aws_vpc.main.cidr_block :           Ana VPC IP bloğunu referans alır. Burada 10.0.0.0/16 kullanılır.
  # 8                       :           /16 bloğunu /24 subnetlere böler. 16 + 8 = /24.
  # count.index             :           Her subnet için farklı index kullanır. 0, 1, 2.
  #0		10.0.0.0/24
  #1		10.0.1.0/24
  #2		10.0.2.0/24



  availability_zone = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]
  # Subnetleri mevcut AZ'lere sırayla dağıtır.

  map_public_ip_on_launch = true # Bu subnet içinde oluşan EC2'lere otomatik public IP atanmasını sağlar.

  enable_resource_name_dns_a_record_on_launch = true # EC2 başlatıldığında DNS A kaydı oluşturulmasını sağlar.

  tags = {                                              # Subnet için tag bloğu.
    Name = "public-subnet-terraform-${count.index + 1}" # Subnet isimleri public-subnet-terraform-1/2/3 olur.
  }
}




# =========================================================
# INTERNET GATEWAY OLUŞTURMA
# VPC'nin internete çıkabilmesi için Internet Gateway gerekir.
# Public subnetlerin internet erişimi bu kaynak üzerinden sağlanır.
# =========================================================

resource "aws_internet_gateway" "main" { # aws_internet_gateway tipinde main isimli kaynak oluşturur.
  vpc_id = aws_vpc.main.id               # Internet Gateway'i oluşturduğumuz VPC'ye bağlar.

  tags = {             # Internet Gateway için tag bloğu.
    Name = "main2-igw" # AWS Console'da görünen Internet Gateway adıdır.
  }
}





# =========================================================
# ROUTE TABLE OLUŞTURMA
# Subnetlerin trafik yönlendirme kurallarını tutar.
# Public subnetlerin internete çıkması için bu route table kullanılacak.
# =========================================================
resource "aws_route_table" "public" { # Public subnetler için route table oluşturur.
  vpc_id = aws_vpc.main.id            # Route table'ın hangi VPC'ye ait olduğunu belirtir.

  tags = {                      # Route table tag bloğu.
    Name = "public-route-table" # AWS Console'da görünen route table adıdır.
  }
}




# =========================================================
# INTERNET ROUTE
# 0.0.0.0/0 tüm internet trafiğini temsil eder.
# Bu trafik Internet Gateway'e gönderilir.
# =========================================================
resource "aws_route" "internet_access" {                # Route table içine internet çıkış route'u ekler.
  route_table_id         = aws_route_table.public.id    # Route'un ekleneceği route table ID'sidir.
  destination_cidr_block = "0.0.0.0/0"                  # Tüm dış dünya/internet trafiğini temsil eder.
  gateway_id             = aws_internet_gateway.main.id # Bu trafiğin Internet Gateway üzerinden çıkmasını sağlar.
}




# =========================================================
# ROUTE TABLE ASSOCIATION
# Oluşturulan 3 public subnet'i public route table ile ilişkilendirir.
# Böylece subnetlerdeki kaynaklar internet route'unu kullanabilir.
# =========================================================
resource "aws_route_table_association" "public" {    # Subnet ile route table arasında bağlantı kurar.
  count          = 3                                 # 3 subnet için 3 association oluşturur.
  subnet_id      = aws_subnet.public[count.index].id # Her indexte ilgili subnet ID'sini alır.
  route_table_id = aws_route_table.public.id         # Tüm subnetleri aynı public route table'a bağlar.
}




# =========================================================
# SECURITY GROUP OLUŞTURMA
# EC2 instance için firewall görevi görür.
# Ingress gelen trafiği, egress çıkan trafiği kontrol eder.
# =========================================================
resource "aws_security_group" "web_sg" {     # web_sg isimli Security Group oluşturur.
  name        = "web-sg"                     # Security Group adı.
  description = "Allow SSH and HTTP traffic" # Security Group açıklaması.
  vpc_id      = aws_vpc.main.id              # Security Group'un hangi VPC içinde oluşturulacağını belirtir.

  ingress {                                      # Gelen trafik kuralı bloğu.
    description = "Allow SSH from admin IP only" # Kural açıklaması.
    from_port   = 22                             # Başlangıç portu 22.
    to_port     = 22                             # Bitiş portu 22.
    protocol    = "tcp"                          # TCP protokolü kullanılır.
    cidr_blocks = [var.admin_cidr]               # [ÖDEV - GÖREV 1] SSH sadece admin_cidr içindeki IP'den kabul edilir.
  }

  ingress {                     # İkinci gelen trafik kuralı.
    description = "Allow HTTP"  # Kural açıklaması.
    from_port   = 80            # HTTP başlangıç portu.
    to_port     = 80            # HTTP bitiş portu.             
    protocol    = "tcp"         # TCP protokolü kullanılır.
    cidr_blocks = ["0.0.0.0/0"] # Her yerden HTTP erişimine izin verir. Web sitesine dışarıdan erişim için açık kalmalı.
  }

  egress {                      # Çıkış trafik kuralı.
    from_port   = 0             # Tüm portları kapsamak için 0 kullanılır.
    to_port     = 0             # Tüm portları kapsamak için 0 kullanılır.
    protocol    = "-1"          # -1 means all protocols        # -1 tüm protokoller anlamına gelir.
    cidr_blocks = ["0.0.0.0/0"] # EC2'nin internete/tüm hedeflere çıkmasına izin verir.
  }

  tags = {          # Security Group tag bloğu.
    Name = "web-sg" # AWS Console'da görünen isim.
  }
}



# =========================================================
# KEY PAIR TANIMI
# EC2 instance'a SSH ile bağlanabilmek için public key AWS'e yüklenir.
# Private key local makinede kalır, public key AWS tarafına gönderilir.
# =========================================================
resource "aws_key_pair" "deployer" { # AWS üzerinde key pair oluşturur.
  key_name = "deployer-key"          # AWS Console'da görünecek key pair adıdır.
  //public_key = file("~/.ssh/id_ed25519.pub")                    # Alternatif kullanım. Bazı sistemlerde ~ doğrudan çözümlenmeyebilir.
  public_key = file("${pathexpand("~/.ssh/id_ed25519.pub")}") # Local makinedeki public SSH key dosyasını okur.
}




# =========================================================
# EC2 INSTANCE OLUŞTURMA
# Public subnet içinde t3.micro tipinde bir EC2 oluşturur.
# Security Group, Key Pair ve user_data bu instance'a bağlanır.
# =========================================================
resource "aws_instance" "host" {          # aws_instance tipinde host isimli EC2 kaynağı oluşturur.
  ami           = "ami-04e49d62cf88738f1" # EC2'nin kullanılacağı Amazon Machine Image ID'sidir. Region'a göre değişir.
  instance_type = "t3.micro"              # EC2 instance tipi. Free tier için uygun olabilir ama region/hesap durumuna göre kontrol edilmelidir.
  subnet_id     = aws_subnet.public[0].id # EC2'nin oluşturulacağı subnet. Burada ilk public subnet seçiliyor.


  key_name = aws_key_pair.deployer.key_name # EC2'ye SSH bağlantısı için kullanılacak key pair adını bağlar.

  vpc_security_group_ids = [aws_security_group.web_sg.id] # EC2'ye atanacak Security Group ID listesidir.

  user_data = file("user_data.sh") # EC2 ilk açıldığında çalışacak bash script dosyasını okur.
  #Terraform çalışırken user_data.sh dosyasını okuyor ve içeriğini EC2'ye gönderiyor.


  # terraform apply
  #        ↓
  # EC2 oluşturuluyor
  #        ↓
  # AWS EC2 açılıyor
  #        ↓
  # user_data.sh çalışıyor
  #        ↓
  # Sunucu hazırlanıyor



  tags = {                                  # EC2 tag bloğu.
    Name        = "terraform-odev-instance" # [ÖDEV - GÖREV 2] AWS Console'da EC2 instance adı olarak görünür.
    Environment = "training"                # [ÖDEV - GÖREV 2] Kaynağın hangi ortama ait olduğunu belirtir.
  }
}




# =========================================================
# [ÖDEV - GÖREV 3] OUTPUT
# terraform apply bittiğinde EC2'nin public IP'sini terminale basar.
# Sonradan tekrar görmek için: terraform output web_public_ip
# =========================================================
output "web_public_ip" {
  description = "Web sunucusunun (EC2) public IP adresi"
  value       = aws_instance.host.public_ip # aws_instance.host kaynağının public_ip attribute'unu okur.
}
