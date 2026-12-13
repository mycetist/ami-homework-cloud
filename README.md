# ДЗ-4

ФИО: Архипов Антон Александрович

Ожидаемая оценка: 8

Ожидаемые Terraform-бонусы: 2

## 4 балла

Зарегистрирован аккаунт Yandex Cloud и активирован грант

![консоль Yandex Cloud](level4.png)

## 6 баллов

- Создана облачная сеть
- Создана подсеть (адреса `10.10.0.0/24`, зона `ru-central1-a`)
- VM `compute-vm-2-1-10-hdd-1796129735888` на Ubuntu 24.04

Диапазон подсети: `10.10.0.0/24`, внутренний IP: `10.10.0.24`, внешний IP: `51.250.88.213`

![сеть и подсеть](level6.png)

![обзор виртуальной машины](level6-2.png)

![обзор виртуальной машины 2](level6-3.png)

Работает ssh подключение через внешний адрес:

```
me@mac ~ % ssh hw4user@51.250.88.213
...
hw4user@compute-vm-2-1-10-hdd-1796129735888:~$ hostname
compute-vm-2-1-10-hdd-1796129735888
hw4user@compute-vm-2-1-10-hdd-1796129735888:~$ ip -brief address
lo               UNKNOWN        127.0.0.1/8 ::1/128 
eth0             UP             10.10.0.24/24 metric 100 fe80::d20d:1eff:fef2:b33e/64 
hw4user@compute-vm-2-1-10-hdd-1796129735888:~$ 
```

### Terraform

Поднял сеть `hw4-tf-net` (подсеть `hw4-tf-subnet`)

Код в `main.tf`

**Команды:**

```bash
export YC_TOKEN=$(yc iam create-token)
export YC_CLOUD_ID=$(yc config get cloud-id)
export YC_FOLDER_ID=$(yc config get folder-id)
terraform init
terraform plan
terraform apply
terraform destroy
```

**Логи:**

```
Apply complete! Resources: 4 added, 0 changed, 0 destroyed.

Outputs:

external_ip = "51.250.76.33"
internal_ip = "10.20.0.33"
```

```
The authenticity of host '51.250.76.33 (51.250.76.33)' can't be established.
ED25519 key fingerprint is: SHA256:8MDSjGiVi7tX4BqrJq8JQ4KX0YNuNM3dgYmFykHBFgI
This key is not known by any other names.
Are you sure you want to continue connecting (yes/no/[fingerprint])? yes
Warning: Permanently added '51.250.76.33' (ED25519) to the list of known hosts.

...

  System load:  0.03              Processes:             100
  Usage of /:   23.0% of 9.04GB   Users logged in:       0
  Memory usage: 18%               IPv4 address for eth0: 10.20.0.33
  Swap usage:   0%


Expanded Security Maintenance for Applications is not enabled.

0 updates can be applied immediately.

Enable ESM Apps to receive additional future security updates.
See https://ubuntu.com/esm or run: sudo pro status


The list of available updates is more than a week old.
To check for new updates run: sudo apt update


The programs included with the Ubuntu system are free software;
the exact distribution terms for each program are described in the
individual files in /usr/share/doc/*/copyright.

Ubuntu comes with ABSOLUTELY NO WARRANTY, to the extent permitted by
applicable law.

[?2004h]0;hw4user@hw4-vm: ~[01;32mhw4user@hw4-vm[00m:[01;34m~[00m$ hostname
[?2004l
hw4-vm
[?2004h]0;hw4user@hw4-vm: ~[01;32mhw4user@hw4-vm[00m:[01;34m~[00m$ [7m ip -brief address[27m ip -brief address
[?2004l
lo               UNKNOWN        127.0.0.1/8 ::1/128 
eth0             UP             10.20.0.33/24 metric 100 fe80::d20d:71ff:fe5f:ed9/64 
[?2004h]0;hw4user@hw4-vm: ~[01;32mhw4user@hw4-vm[00m:[01;34m~[00m$ exit[K[K[K[Kexit
[?2004l
logout
Connection to 51.250.76.33 closed.
```

## 8 баллов

Все сразу создано через Terraform (команды без изменений, см. ранее):
- `main.tf` (сеть, подсеть, `hw4-vm`)
- `main8.tf` (балансировщик, 2 backend VM)

![схема](level8chart.png)

- `hw4-backend-1` (`10.20.0.7`) и `hw4-backend-2` (`10.20.0.26`): без публичных IP, `code/simple_web/server.py` работает через cloud-init
- `hw4-alb` (`89.169.152.216`): HTTP :80, каждые 2с делает health check `GET /health` (порт :8080)
- `hw4-vm` (`10.20.0.15`): дополнительная ВМ, открываем доступ к бэкэнду по ssh (порт :22)

**Настройки доступа:**
- `hw4-sg-alb`: вход на 80 через внешний интернет, 30080 от `loadbalancer_healthchecks`
- `hw4-sg-backend`: вход на 8080 только из `hw4-sg-alb`, 22 только из `hw4-sg-ssh`
- `hw4-sg-ssh`: вход 22 с интернета

Весь лог лежит в файле `level8.log`, вот он по секциям:

### 1. Ответы от обоих VM

```
$ for i in {1..10}; do curl -s http://89.169.152.216/; echo; done
{"message": "Hello from vm-1", "hostname": "vm-1"}
{"message": "Hello from vm-2", "hostname": "vm-2"}
{"message": "Hello from vm-1", "hostname": "vm-1"}
{"message": "Hello from vm-2", "hostname": "vm-2"}
{"message": "Hello from vm-2", "hostname": "vm-2"}
```

### 2. Остановка сервиса

```
$ ssh -J hw4user@89.169.156.45 hw4user@10.20.0.7 sudo systemctl stop web
$ for i in {1..5}; do curl -s http://89.169.152.216/; echo; done
{"message": "Hello from vm-2", "hostname": "vm-2"}
{"message": "Hello from vm-2", "hostname": "vm-2"}
{"message": "Hello from vm-2", "hostname": "vm-2"}
{"message": "Hello from vm-2", "hostname": "vm-2"}
{"message": "Hello from vm-2", "hostname": "vm-2"}
```

![вм упала](level8unhealthy.png)

### 3. Доступ закрыт
```
$ yc compute instance list
| hw4-backend-2 | ru-central1-a | RUNNING |               | 10.20.0.26  |
| hw4-backend-1 | ru-central1-a | RUNNING |               | 10.20.0.7   |
| hw4-vm        | ru-central1-a | RUNNING | 89.169.156.45 | 10.20.0.15  |

$ yc vpc security-group get hw4-sg-backend
  - direction: INGRESS
    ports: 22
    security_group_id: enpb62oqdairg7m5imn7   # hw4-sg-ssh
  - direction: INGRESS
    ports: 8080
    security_group_id: enpda86ppv6aoj64hqp8   # hw4-sg-alb

$ ssh hw4user@89.169.156.45 curl -m 5 http://10.20.0.7:8080/
curl: (28) Connection timed out after 5002 milliseconds
```

![обе вм healthy](level8healthy.png)