locals {
  zabbix_network = "${var.project_name}-network"
  common_env = [
    "TZ=${var.timezone}",
    "POSTGRES_USER=${var.db_user}",
    "POSTGRES_PASSWORD=${var.db_password}",
    "POSTGRES_DB=${var.db_name}",
  ]
}

resource "docker_network" "zabbix" {
  name = local.zabbix_network
}

resource "docker_volume" "db" {
  name = "${var.project_name}-db-data"
}

resource "docker_volume" "server" {
  name = "${var.project_name}-server-data"
}

resource "docker_volume" "logs" {
  name = "${var.project_name}-logs"
}

resource "docker_image" "db" {
  name         = var.timescaledb_image
  keep_locally = true
}

resource "docker_image" "server" {
  name         = "zabbix/zabbix-server-pgsql:alpine-${var.zabbix_version}"
  keep_locally = true
}

resource "docker_image" "web" {
  name         = "zabbix/zabbix-web-nginx-pgsql:alpine-${var.zabbix_version}"
  keep_locally = true
}

resource "docker_image" "agent" {
  name         = "zabbix/zabbix-agent2:alpine-${var.zabbix_version}"
  keep_locally = true
}

resource "docker_container" "db" {
  name  = "${var.project_name}-db"
  image = docker_image.db.image_id

  env = concat(local.common_env, ["PGDATA=/var/lib/postgresql/data/pgdata"])

  volumes {
    volume_name    = docker_volume.db.name
    container_path = "/var/lib/postgresql/data"
  }

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.db_user} -d ${var.db_name}"]
    interval = "10s"
    timeout  = "5s"
    retries  = 10
  }

  restart       = "unless-stopped"
  security_opts = ["no-new-privileges:true"]

  networks_advanced {
    name = docker_network.zabbix.name
  }
}

resource "docker_container" "server" {
  name  = "${var.project_name}-server"
  image = docker_image.server.image_id

  env = concat(local.common_env, [
    "DB_SERVER_HOST=${docker_container.db.name}",
    "DB_SERVER_PORT=5432",
    "ZBX_STARTPOLLERS=8",
    "ZBX_CACHESIZE=128M",
    "ENABLE_TIMESCALEDB=true",
  ])

  ports {
    internal = 10051
    external = var.zbx_port
    protocol = "tcp"
  }

  volumes {
    volume_name    = docker_volume.server.name
    container_path = "/var/lib/zabbix"
  }

  volumes {
    volume_name    = docker_volume.logs.name
    container_path = "/var/log/zabbix"
  }

  healthcheck {
    test         = ["CMD-SHELL", "nc -z 127.0.0.1 10051 || exit 1"]
    interval     = "30s"
    timeout      = "10s"
    retries      = 3
    start_period = "180s"
  }

  depends_on    = [docker_container.db]
  restart       = "unless-stopped"
  security_opts = ["no-new-privileges:true"]

  networks_advanced {
    name = docker_network.zabbix.name
  }
}

resource "docker_container" "web" {
  name  = "${var.project_name}-web"
  image = docker_image.web.image_id

  env = concat(local.common_env, [
    "DB_SERVER_HOST=${docker_container.db.name}",
    "DB_SERVER_PORT=5432",
    "ZBX_SERVER_HOST=${docker_container.server.name}",
    "PHP_TZ=${var.timezone}",
  ])

  ports {
    internal = 8080
    external = var.web_port
  }

  healthcheck {
    test         = ["CMD-SHELL", "wget --spider --quiet http://127.0.0.1:8080/ || exit 1"]
    interval     = "30s"
    timeout      = "10s"
    retries      = 3
    start_period = "30s"
  }

  depends_on    = [docker_container.db, docker_container.server]
  restart       = "unless-stopped"
  security_opts = ["no-new-privileges:true"]

  networks_advanced {
    name = docker_network.zabbix.name
  }
}

resource "docker_container" "agent" {
  name  = "${var.project_name}-agent"
  image = docker_image.agent.image_id

  env = [
    "ZBX_SERVER_HOST=${docker_container.server.name}",
    "ZBX_HOSTNAME=${var.agent_hostname}",
    "TZ=${var.timezone}",
  ]

  healthcheck {
    test         = ["CMD-SHELL", "nc -z 127.0.0.1 10050 || exit 1"]
    interval     = "30s"
    timeout      = "10s"
    retries      = 3
    start_period = "30s"
  }

  depends_on    = [docker_container.server]
  restart       = "unless-stopped"
  security_opts = ["no-new-privileges:true"]

  networks_advanced {
    name = docker_network.zabbix.name
  }
}
