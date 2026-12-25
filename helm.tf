
resource "helm_release" "karpenter" {
  name       = "karpenter"
  namespace  = "kube-system"

  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = var.Karpenter_version

  create_namespace = false

  wait    = true
  timeout = 600
  atomic  = true

  # Existing EKS cluster configuration
  set {
    name  = "settings.clusterName"
    value = var.cluster_name
  }

  set {
    name  = "settings.clusterEndpoint"
    value = var.cluster_endpoint
  }

  # Service account for EKS Pod Identity
  set {
    name  = "serviceAccount.create"
    value = "true"
  }

  set {
    name  = "serviceAccount.name"
    value = "karpenter"
  }

  # Controller resources
  set {
    name  = "controller.resources.requests.cpu"
    value = "1"
  }

  set {
    name  = "controller.resources.requests.memory"
    value = "1Gi"
  }

  set {
    name  = "controller.resources.limits.cpu"
    value = "1"
  }

  set {
    name  = "controller.resources.limits.memory"
    value = "1Gi"
  }

  depends_on = [
    aws_eks_pod_identity_association.karpenter,
    aws_iam_role_policy_attachment.controller
  ]
}
