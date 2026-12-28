output "gke_name" {
  value = google_container_cluster.gke.name
}
output "gke_zone" {
  value = google_container_cluster.gke.location
}
output "vm_external_ip" {
  value = google_compute_instance.loadgen_vm.network_interface[0].access_config[0].nat_ip
}
output "get_credentials_cmd" {
  value = "gcloud container clusters get-credentials ${google_container_cluster.gke.name} --zone ${google_container_cluster.gke.location} --project ${var.project_id}"
}
