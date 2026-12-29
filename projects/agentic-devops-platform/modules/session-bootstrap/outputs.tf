output "operator_release" {
  description = "What is installed, for the session summary."
  value = {
    namespace     = helm_release.operator.namespace
    chart_version = helm_release.operator.version
    image_digest  = var.image_digest
  }
}

output "session_name" {
  description = "kubectl get session <name> shows the drain status."
  value       = var.cluster_name
}
