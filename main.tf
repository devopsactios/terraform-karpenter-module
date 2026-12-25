resource "aws_eks_pod_identity_association" "karpenter" {
  cluster_name    = var.cluster_name
  namespace       = "kube-system"
  service_account = "karpenter"

  role_arn = aws_iam_role.controller.arn
}


resource "aws_eks_access_entry" "karpenter_node" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.node.arn
  type          = "EC2_LINUX"
}

resource "kubernetes_manifest" "karpenter_nodeclass" {
  manifest = yamldecode(
    file("${path.module}/nodeclass.yaml")
  )

  depends_on = [
    helm_release.karpenter
  ]
}

resource "kubernetes_manifest" "karpenter_nodepool" {
  manifest = yamldecode(
    file("${path.module}/nodepool.yaml")
  )

  depends_on = [
    kubernetes_manifest.karpenter_nodeclass
  ]
}
