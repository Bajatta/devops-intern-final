# Tag of the image to deploy (commit SHA published by CI, never just "latest")
variable "image_tag" {
  type        = string
  description = "GHCR image tag (commit SHA)"
  default     = "ff61771a6904b2d96b7cc4551235431bcd4619c0"
}

job "nginx-app" {
  datacenters = ["dc1"]
  type        = "service"

  group "web" {
    count = 1

    # Dynamic host port named "http", mapped to container port 8080
    network {
      port "http" {
        to = 8080
      }
    }

    # Rolling update, roll back automatically if the new version is unhealthy
    update {
      max_parallel     = 1
      health_check     = "checks"
      min_healthy_time = "10s"
      healthy_deadline = "2m"
      auto_revert      = true
    }

    # Restart the task on the same node if it crashes
    restart {
      attempts = 3
      interval = "5m"
      delay    = "15s"
      mode     = "fail"
    }

    # If restarts keep failing, move the allocation elsewhere
    reschedule {
      delay          = "30s"
      delay_function = "exponential"
      max_delay      = "5m"
      unlimited      = true
    }

    # Register in Consul with an HTTP health check on /healthz
    service {
      name     = "nginx-app"
      port     = "http"
      provider = "consul"

      check {
        type     = "http"
        path     = "/healthz"
        interval = "10s"
        timeout  = "2s"
      }
    }

    task "nginx" {
      driver = "docker"

      config {
        image = "ghcr.io/bajatta/devops-intern-final:${var.image_tag}"
        ports = ["http"]
      }

      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}
