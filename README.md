# Лабораторна робота №4: IaC. Terraform. Ansible

## Опис

У цій лабораторній роботі реалізовано розгортання Python/FastAPI-застосунку з лабораторної роботи №1 у багатовузловій архітектурі.

Система складається з двох віртуальних машин:

| VM | Роль | IP |
|---|---|---|
| worker | nginx + web application | `192.168.0.186` |
| db | PostgreSQL database | `192.168.0.185` |

Архітектура:

```text
Client
  |
  v
worker VM
  nginx: 0.0.0.0:80
  |
  v
web application: 127.0.0.1:8080
  |
  v
db VM
  PostgreSQL: 192.168.0.185:5432
```

Клієнти взаємодіють із системою тільки через nginx на worker VM. Web application працює локально на worker VM і підключається до PostgreSQL на окремій db VM.

```
## Структура репозиторію
.
├── terraform/
│   ├── main.tf
│   ├── outputs.tf
│   └── README.md
├── ansible/
│   ├── inventory.ini
│   ├── site.yml
│   ├── requirements.yml
│   ├── group_vars/
│   │   └── all.yml
│   └── roles/
│       ├── common/
│       ├── db/
│       ├── webapp/
│       └── nginx/
├── app/
├── db/
├── requirements.txt
└── README.md
```
## Terraform

Через нестабільність VirtualBox provider на Windows у цій реалізації використовуються вже створені VirtualBox VM. Terraform-файли фіксують параметри інфраструктури та IP-адреси вузлів.

### Запуск Terraform
```
cd terraform
terraform init
terraform apply
terraform output
```
Очікуваний результат:
```
worker_ip = "192.168.0.186"
db_ip     = "192.168.0.185"
Ansible
```
## Ansible використовується для ідемпотентного налаштування обох VM.

### Inventory
```
[workers]
worker ansible_host=192.168.0.186

[db]
database ansible_host=192.168.0.185

[all:vars]
ansible_user=admin
ansible_python_interpreter=/usr/bin/python3
```
### Встановлення Ansible collections
```
cd ansible
ansible-galaxy collection install -r requirements.yml
```
### Перевірка доступності VM
`ansible all -i inventory.ini -m ping --ask-pass --ask-become-pass`

Очікувано:

worker | SUCCESS
database | SUCCESS
### Запуск playbook
`ansible-playbook -i inventory.ini site.yml --ask-pass --ask-become-pass`
## Ansible roles
### common

Роль common виконується на всіх VM:

* встановлює базові пакети;
* створює користувача ansible;
* налаштовує passwordless sudo для ansible;
* створює користувача teacher;
* створює файл /home/student/gradebook;
* записує у файл номер варіанту: 5.

Перевірка:
```
ssh admin@192.168.0.186 "cat /home/student/gradebook"
ssh admin@192.168.0.185 "cat /home/student/gradebook"
```
Очікувано:

`5`
### db

Роль db виконується на db VM:

* встановлює PostgreSQL;
* налаштовує postgresql.conf;
* налаштовує pg_hba.conf;
* створює базу даних mywebapp;
* створює користувача БД;
* відкриває доступ до PostgreSQL тільки з worker VM;
* вмикає firewall.
### webapp

Роль webapp виконується на worker VM:

* створює системного користувача app;
* створює користувача operator;
* копіює код застосунку в /opt/mywebapp;
* створює Python virtual environment;
* встановлює залежності з requirements.txt;
* генерує /etc/mywebapp/config.yaml через Ansible template;
* створює systemd unit mywebapp.service;
* запускає застосунок на 127.0.0.1:8080.
###  nginx

Роль nginx виконується на worker VM:

* встановлює nginx;
* генерує nginx config через Ansible template;
* проксуює запити з 0.0.0.0:80 на 127.0.0.1:8080;
* перезавантажує nginx після зміни конфігурації.
* Користувачі

| Користувач| Де створюється| Призначення|
|---|---|---|
| ansible| worker, db | автоматичне налаштування, passwordless sudo |
| teacher | worker, db | користувач для перевірки, пароль `12345678` |
| ansible| worker | системний користувач для запуску застосунку |
| teacher | worker | обмежене керування web app і nginx, пароль `12345678` | 

Користувач operator має право виконувати тільки обмежений набір sudo-команд:
```
systemctl start mywebapp
systemctl stop mywebapp
systemctl restart mywebapp
systemctl status mywebapp
systemctl reload nginx
```
Перевірка:
```
ssh operator@192.168.0.186
sudo systemctl status mywebapp
sudo systemctl restart mywebapp
sudo systemctl reload nginx
```
Перевірка забороненої команди:

`sudo apt update`

Очікувано: команда не повинна виконатися через обмежені sudo-права.

### Перевірка сервісів
Worker VM
```
ssh admin@192.168.0.186 "sudo systemctl status mywebapp --no-pager"
ssh admin@192.168.0.186 "sudo systemctl status nginx --no-pager"
```
DB VM
```
ssh admin@192.168.0.185 "sudo systemctl status postgresql@16-main --no-pager"
ssh admin@192.168.0.185 "sudo pg_lsclusters"
```
### Health checks

Перевірка з машини користувача:
```
curl -i http://192.168.0.186/
curl -i http://192.168.0.186/health/alive
curl -i http://192.168.0.186/health/ready
curl -i http://192.168.0.186/items
```
Очікувано:

* /повертає HTML-сторінку застосунку;
* /health/alive повертає 200 OK;
* /health/ready повертає 200 OK, якщо web application має доступ до БД;
* /items повертає список items або порожній список.
### Перевірка мережевих обмежень

PostgreSQL має бути доступний з worker VM:

`ssh admin@192.168.0.186 "nc -vz 192.168.0.185 5432"`

Очікувано:

`succeeded`

З інших машин доступ до PostgreSQL має бути заблокований firewall.

### Ідемпотентність

Повторний запуск Ansible playbook не повинен вносити змін, якщо стан системи вже відповідає опису:

`ansible-playbook -i inventory.ini site.yml --ask-pass --ask-become-pass`

Очікувано: більшість task мають статус ok, а кількість changed має бути мінімальною.

### Використані технології
* Terraform
* Ansible
* VirtualBox
* Ubuntu Server
* PostgreSQL
* FastAPI
* Uvicorn
* nginx
* systemd
* ufw
