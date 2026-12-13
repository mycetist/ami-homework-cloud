resource "yandex_vpc_security_group" "alb" {
  name       = "hw4-sg-alb"
  network_id = yandex_vpc_network.net.id

  ingress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_vpc_security_group" "backend" {
  name       = "hw4-sg-backend"
  network_id = yandex_vpc_network.net.id

  ingress {
    protocol          = "TCP"
    port              = 8080
    security_group_id = yandex_vpc_security_group.alb.id
  }

  ingress {
    protocol          = "TCP"
    port              = 22
    security_group_id = yandex_vpc_security_group.ssh.id
  }

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_compute_instance" "backend" {
  count    = 2
  name     = "hw4-backend-${count.index + 1}"
  hostname = "hw4-backend-${count.index + 1}"

  resources {
    cores         = 2
    memory        = 1
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
    }
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.subnet.id
    security_group_ids = [yandex_vpc_security_group.backend.id]
  }

  metadata = {
    user-data = <<-EOT
      #cloud-config
      users:
        - name: hw4user
          shell: /bin/bash
          sudo: ALL=(ALL) NOPASSWD:ALL
          ssh_authorized_keys:
            - ${trimspace(file(pathexpand("~/.ssh/id_ed25519.pub")))}
      write_files:
        - path: /opt/web/server.py
          encoding: b64
          content: ${filebase64("${path.module}/code/simple_web/server.py")}
        - path: /etc/systemd/system/web.service
          content: |
            [Service]
            Environment=INSTANCE_NAME=vm-${count.index + 1}
            ExecStart=/usr/bin/python3 /opt/web/server.py
            Restart=always
            [Install]
            WantedBy=multi-user.target
      runcmd:
        - systemctl daemon-reload
        - systemctl enable --now web
    EOT
  }
}

resource "yandex_alb_target_group" "web" {
  name = "hw4-tg"

  target {
    subnet_id  = yandex_vpc_subnet.subnet.id
    ip_address = yandex_compute_instance.backend[0].network_interface[0].ip_address
  }

  target {
    subnet_id  = yandex_vpc_subnet.subnet.id
    ip_address = yandex_compute_instance.backend[1].network_interface[0].ip_address
  }
}

resource "yandex_alb_backend_group" "web" {
  name = "hw4-bg"

  http_backend {
    name             = "web"
    port             = 8080
    target_group_ids = [yandex_alb_target_group.web.id]

    healthcheck {
      timeout             = "1s"
      interval            = "2s"
      healthy_threshold   = 2
      unhealthy_threshold = 2

      http_healthcheck {
        path = "/health"
      }
    }
  }
}

resource "yandex_alb_http_router" "web" {
  name = "hw4-router"
}

resource "yandex_alb_virtual_host" "web" {
  name           = "hw4-vhost"
  http_router_id = yandex_alb_http_router.web.id

  route {
    name = "all"

    http_route {
      http_route_action {
        backend_group_id = yandex_alb_backend_group.web.id
      }
    }
  }
}

resource "yandex_alb_load_balancer" "web" {
  name               = "hw4-alb"
  network_id         = yandex_vpc_network.net.id
  security_group_ids = [yandex_vpc_security_group.alb.id]

  allocation_policy {
    location {
      zone_id   = "ru-central1-a"
      subnet_id = yandex_vpc_subnet.subnet.id
    }
  }

  listener {
    name = "http"

    endpoint {
      address {
        external_ipv4_address {}
      }
      ports = [80]
    }

    http {
      handler {
        http_router_id = yandex_alb_http_router.web.id
      }
    }
  }
}

output "alb_ip" {
  value = yandex_alb_load_balancer.web.listener[0].endpoint[0].address[0].external_ipv4_address[0].address
}

output "backend_ips" {
  value = yandex_compute_instance.backend[*].network_interface[0].ip_address
}
