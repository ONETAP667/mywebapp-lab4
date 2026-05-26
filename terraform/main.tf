terraform {
  required_version = ">= 1.5.0"
}

locals {
  worker_name = "lab4-worker"
  db_name     = "lab4-db"

  worker_ip = "192.168.56.103"
  db_ip     = "192.168.56.102"
}