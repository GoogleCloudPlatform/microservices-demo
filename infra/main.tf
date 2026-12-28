terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_compute_firewall" "allow_ssh_iap" {
  name    = "boutiqueops-allow-ssh-iap"
  network = "default"
  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["loadgen"]
}

resource "google_compute_firewall" "allow_http_https" {
  name    = "boutiqueops-allow-http-https"
  network = "default"
  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["boutiqueops-web"]
}

resource "google_container_cluster" "gke" {
  name                     = "boutiqueops-gke"
  location                 = var.zone
  remove_default_node_pool = true
  initial_node_count       = 1
  deletion_protection      = false

  resource_labels = {
    project = "boutiqueops"
    env     = "dev"
    team    = "team3"
  }
}

resource "google_container_node_pool" "primary_nodes" {
  name       = "primary-pool"
  location   = var.zone
  cluster    = google_container_cluster.gke.name
  node_count = 2

  node_config {
    machine_type = "e2-standard-2"
    disk_size_gb = 30
    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]
    labels = {
      project = "boutiqueops"
      env     = "dev"
    }
  }
}

resource "google_compute_instance" "loadgen_vm" {
  name         = "boutiqueops-loadgen"
  machine_type = "e2-small"
  zone         = var.zone
  tags         = ["loadgen"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2204-lts"
      size  = 20
      type  = "pd-balanced"
    }
  }

  network_interface {
    network = "default"
    access_config {}
  }

  labels = {
    project = "boutiqueops"
    env     = "dev"
    role    = "loadgen"
  }
}

resource "google_compute_resource_policy" "daily_snapshot" {
  name   = "boutiqueops-vm-daily-backup"
  region = var.region

  snapshot_schedule_policy {
    schedule {
      daily_schedule {
        days_in_cycle = 1
        start_time    = "02:00"
      }
    }
    retention_policy {
      max_retention_days    = 7
      on_source_disk_delete = "KEEP_AUTO_SNAPSHOTS"
    }
  }
}

resource "google_compute_disk_resource_policy_attachment" "attach_backup" {
  name = google_compute_resource_policy.daily_snapshot.name
  disk = google_compute_instance.loadgen_vm.name
  zone = var.zone
}
