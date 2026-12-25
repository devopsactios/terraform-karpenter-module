variable "project" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "subnet_tier" {
  description = "Subnet tier where Karpenter nodes should launch"
  type        = string
  default     = "private"
}

variable "region" {
    type = string
  
}

variable "cluster_name" {
    type = string
  
}

variable "cluster_endpoint" {
    description = "existing cluster endpoint"

    type = string
  
}

variable "cluster_certificate_authority_data" {
    description = "EKS cluster certificate authority data"
    type = string

  
}

variable "cluster_version" {
    description = "Kubernetes version of existing EKS cluster"
    type = string
}

variable "node_role_name" {
  description = "IAM role name for Karpenter EC2 nodes"
  type        = string
}

variable "discovery_tag_value" {
    description = "Karpenter discovery tag value for private subnets and security groups"
    type = string
}

variable "karpenter_version" {
    description = "karpenter helm chart version"
    type = string
    default = "1.15.5"
  
}



