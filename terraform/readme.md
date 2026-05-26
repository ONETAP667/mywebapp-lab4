# Terraform

Через нестабільність VirtualBox provider на Windows у цій реалізації використовується вже створена інфраструктура у VirtualBox.

Terraform фіксує параметри інфраструктури:
- worker VM: 192.168.56.103
- db VM: 192.168.56.102

Перевірка:

```bash
terraform init
terraform apply
terraform output