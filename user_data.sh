#!/bin/bash

# Bu satır script'in bash shell ile çalıştırılacağını belirtir.
# EC2 instance ilk açıldığında AWS user_data içeriğini bu yorumlayıcı ile çalıştırır.

sudo yum update -y
# Sunucudaki mevcut paket listesini ve kurulu paketleri günceller.
# -y parametresi tüm sorulara otomatik yes cevabı verir.
# Amazon Linux tabanlı sistemlerde yum paket yöneticisi kullanılır.


sudo yum install -y httpd
# Apache HTTP Server kurulur.
# httpd paketi Linux üzerinde web server görevi görür.
# EC2 üzerinde basit bir web sitesi yayınlamak için kullanılır.


sudo yum install -y git
# Git paketi kurulur.
# GitHub üzerindeki web sitesi dosyalarını EC2 içine çekmek için gereklidir.


sudo systemctl start httpd
# Apache web server servisini başlatır.
# Bu komuttan sonra EC2 üzerinde 80 portundan web yayını yapılabilir.


sudo systemctl enable httpd
# Apache servisinin sunucu yeniden başlasa bile otomatik açılmasını sağlar.
# Yani EC2 reboot edilirse httpd tekrar otomatik ayağa kalkar.


cd /var/www/html
# Apache'nin varsayılan web yayın dizinine geçilir.
# Bu klasöre koyulan index.html gibi dosyalar tarayıcıdan görüntülenir.


sudo git clone https://github.com/oguztoy8/terraform-aws-homework.git .
# GitHub üzerindeki alb_site_A reposunu mevcut klasöre indirir.
# Sondaki nokta "." önemlidir.
# Bu nokta, repo içeriğini /var/www/html klasörünün içine doğrudan kopyala anlamına gelir.


sudo rm -rf /var/www/html/.git /var/www/html/.gitignore /var/www/html/.terraform.lock.hcl /var/www/html/*.tf /var/www/html/*.sh
# [GÜVENLİK] Repo Terraform kodunu içerdiği için clone sonrası altyapı dosyaları web dizininden silinir.
# Aksi halde http://<IP>/main.tf ve http://<IP>/.git/ internetten indirilebilirdi.
# Apache sadece repodaki web içeriğini (varsa index.html vb.) ve durum.txt dosyasını yayınlar.


sudo usermod -a -G apache ec2-user
# ec2-user kullanıcısını apache grubuna ekler.
# -a append yani mevcut grupları silmeden yeni gruba ekle demektir.
# -G apache ise eklenecek grubun apache olduğunu belirtir.


sudo chown -R ec2-user:apache /var/www
# /var/www klasörünün sahipliğini değiştirir.
# Kullanıcı sahibi ec2-user olur.
# Grup sahibi apache olur.
# -R parametresi recursive demektir, yani alt klasör ve dosyaların tamamına uygular.


sudo chmod 2775 /var/www && find /var/www -type d -exec sudo chmod 2775 {} \;
# /var/www ve altındaki tüm klasörler için yetki düzenlemesi yapar.
# 2775 içindeki 2, setgid anlamına gelir.
# setgid sayesinde bu klasörde oluşturulan yeni dosya/klasörler apache grubunu miras alır.
# 775 ise owner ve group için okuma/yazma/çalıştırma, others için okuma/çalıştırma yetkisi verir.
# && işareti, ilk komut başarılı olursa ikinci komutu çalıştır anlamına gelir.
# find /var/www -type d ile /var/www altındaki tüm klasörler bulunur.
# -exec sudo chmod 2775 {} \; ile bulunan her klasöre chmod uygulanır.


find /var/www -type f -exec sudo chmod 0664 {} \;
# /var/www altındaki tüm dosyaları bulur.
# Dosyalara 0664 yetkisi verir.
# Owner ve group okuyup yazabilir.
# Others sadece okuyabilir.
# Dosyalarda execute yetkisi verilmez çünkü HTML/CSS/JS dosyaları çalıştırılabilir dosya olmak zorunda değildir.


echo "kurulum tamamlandı" > /var/www/html/durum.txt
# [ÖDEV - GÖREV 4] Apache'nin yayın dizininde durum.txt dosyasını oluşturur.
# > operatörü dosya yoksa oluşturur, varsa içeriğini ezer (append için >> kullanılır).
# git clone'dan SONRA yazılmalı: git clone "." hedefi boş olmayan dizine clone yapamaz.
# user_data root olarak çalıştığı için sudo gerekmez.
# Tarayıcıdan kontrol: http://<EC2_PUBLIC_IP>/durum.txt


chown ec2-user:apache /var/www/html/durum.txt && chmod 0664 /var/www/html/durum.txt
# Dosya, yukarıdaki find komutlarından sonra oluşturulduğu için sahipliği root:root olur.
# Diğer web dosyalarıyla aynı sahiplik ve yetkiye getirilir.


echo "kurulum tamamlandi :)"
# Script sonunda terminal/log çıktısına bilgi mesajı basar.
# User data loglarında bu mesaj görülürse script'in son satıra kadar geldiği anlaşılır.


#               EC2 açılır
#                   ↓
#             Paketler güncellenir
#                   ↓
#               Apache kurulur
#                   ↓
#                Git kurulur
#                   ↓
#               Apache başlatılır
#                   ↓
#           GitHub'tan web sitesi çekilir
#                   ↓
#           Dosya yetkileri düzenlenir
#                   ↓
#           durum.txt oluşturulur
#                   ↓
#              Site yayına alınır