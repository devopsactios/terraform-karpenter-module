
# AWS account and partition are declared in data.tf

# --------------------------------------------------
# 1. EC2 NODE LIFECYCLE POLICY
# --------------------------------------------------

resource "aws_iam_policy" "node_lifecycle" {
  name = "${var.project}-${var.environment}-karpenter-node-lifecycle"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [

      # EC2 resource discovery and launch dependencies
      {
        Effect = "Allow"
        Action = [
          "ec2:RunInstances",
          "ec2:CreateFleet"
        ]
        Resource = [
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}::image/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}::snapshot/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:security-group/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:subnet/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:capacity-reservation/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:placement-group/*"
        ]
      },

      # Launch templates created by Karpenter
      {
        Effect = "Allow"
        Action = [
          "ec2:RunInstances",
          "ec2:CreateFleet"
        ]
        Resource = "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:launch-template/*"

        Condition = {
          StringEquals = {
            "aws:ResourceTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
          }
          StringLike = {
            "aws:ResourceTag/karpenter.sh/nodepool" = "*"
          }
        }
      },

      # Create EC2 resources with Karpenter tags
      {
        Effect = "Allow"
        Action = [
          "ec2:RunInstances",
          "ec2:CreateFleet",
          "ec2:CreateLaunchTemplate"
        ]

        Resource = [
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:fleet/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:instance/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:volume/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:network-interface/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:launch-template/*"
        ]

        Condition = {
          StringEquals = {
            "aws:RequestTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
            "aws:RequestTag/eks:eks-cluster-name" = var.cluster_name
          }

          StringLike = {
            "aws:RequestTag/karpenter.sh/nodepool" = "*"
          }
        }
      },

      # Tag resources during creation
      {
        Effect = "Allow"
        Action = "ec2:CreateTags"

        Resource = [
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:fleet/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:instance/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:volume/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:network-interface/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:launch-template/*"
        ]

        Condition = {
          StringEquals = {
            "aws:RequestTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
            "aws:RequestTag/eks:eks-cluster-name" = var.cluster_name
            "ec2:CreateAction" = [
              "RunInstances",
              "CreateFleet",
              "CreateLaunchTemplate"
            ]
          }

          StringLike = {
            "aws:RequestTag/karpenter.sh/nodepool" = "*"
          }
        }
      },

      # Tag existing Karpenter instances
      {
        Effect = "Allow"
        Action = "ec2:CreateTags"

        Resource = "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:instance/*"

        Condition = {
          StringEquals = {
            "aws:ResourceTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
          }

          StringLike = {
            "aws:ResourceTag/karpenter.sh/nodepool" = "*"
          }

          StringEqualsIfExists = {
            "aws:RequestTag/eks:eks-cluster-name" = var.cluster_name
          }

          "ForAllValues:StringEquals" = {
            "aws:TagKeys" = [
              "eks:eks-cluster-name",
              "karpenter.sh/nodeclaim",
              "Name"
            ]
          }
        }
      },

      # Terminate Karpenter-managed instances
      {
        Effect = "Allow"

        Action = [
          "ec2:TerminateInstances",
          "ec2:DeleteLaunchTemplate",
          "ec2:RebootInstances"
        ]

        Resource = [
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:instance/*",
          "arn:${data.aws_partition.current.partition}:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:launch-template/*"
        ]

        Condition = {
          StringEquals = {
            "aws:ResourceTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
          }

          StringLike = {
            "aws:ResourceTag/karpenter.sh/nodepool" = "*"
          }
        }
      }
    ]
  })
}

# --------------------------------------------------
# 2. IAM INSTANCE PROFILE POLICY
# --------------------------------------------------

resource "aws_iam_policy" "iam_integration" {
  name = "${var.project}-${var.environment}-karpenter-iam-integration"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [

      # Allow passing the Karpenter node role
      {
        Effect = "Allow"
        Action = "iam:PassRole"

        Resource = aws_iam_role.node.arn

        Condition = {
          StringEquals = {
            "iam:PassedToService" = "ec2.amazonaws.com"
          }
        }
      },

      # Create instance profiles
      {
        Effect = "Allow"
        Action = "iam:CreateInstanceProfile"

        Resource = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:instance-profile/*"

        Condition = {
          StringEquals = {
            "aws:RequestTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
            "aws:RequestTag/eks:eks-cluster-name" = var.cluster_name
            "aws:RequestTag/topology.kubernetes.io/region" = var.region
          }

          StringLike = {
            "aws:RequestTag/karpenter.k8s.aws/ec2nodeclass" = "*"
          }
        }
      },

      # Tag instance profiles
      {
        Effect = "Allow"
        Action = "iam:TagInstanceProfile"

        Resource = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:instance-profile/*"

        Condition = {
          StringEquals = {
            "aws:ResourceTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
            "aws:ResourceTag/topology.kubernetes.io/region" = var.region
            "aws:RequestTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
            "aws:RequestTag/eks:eks-cluster-name" = var.cluster_name
            "aws:RequestTag/topology.kubernetes.io/region" = var.region
          }

          StringLike = {
            "aws:ResourceTag/karpenter.k8s.aws/ec2nodeclass" = "*"
            "aws:RequestTag/karpenter.k8s.aws/ec2nodeclass" = "*"
          }
        }
      },

      # Manage Karpenter instance profiles
      {
        Effect = "Allow"

        Action = [
          "iam:AddRoleToInstanceProfile",
          "iam:RemoveRoleFromInstanceProfile",
          "iam:DeleteInstanceProfile"
        ]

        Resource = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:instance-profile/*"

        Condition = {
          StringEquals = {
            "aws:ResourceTag/kubernetes.io/cluster/${var.cluster_name}" = "owned"
            "aws:ResourceTag/topology.kubernetes.io/region" = var.region
          }

          StringLike = {
            "aws:ResourceTag/karpenter.k8s.aws/ec2nodeclass" = "*"
          }
        }
      },

      # Read instance profiles
      {
        Effect = "Allow"

        Action = [
          "iam:GetInstanceProfile",
          "iam:ListInstanceProfiles"
        ]

        Resource = "*"
      }
    ]
  })
}

# --------------------------------------------------
# 3. EKS INTEGRATION POLICY
# --------------------------------------------------

resource "aws_iam_policy" "eks_integration" {
  name = "${var.project}-${var.environment}-karpenter-eks-integration"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"
        Action = "eks:DescribeCluster"

        Resource = "arn:${data.aws_partition.current.partition}:eks:${var.region}:${data.aws_caller_identity.current.account_id}:cluster/${var.cluster_name}"
      }
    ]
  })
}

# --------------------------------------------------
# 4. RESOURCE DISCOVERY POLICY
# --------------------------------------------------

resource "aws_iam_policy" "resource_discovery" {
  name = "${var.project}-${var.environment}-karpenter-resource-discovery"

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [

      # EC2 discovery
      {
        Effect = "Allow"

        Action = [
          "ec2:DescribeCapacityReservations",
          "ec2:DescribeImages",
          "ec2:DescribeInstances",
          "ec2:DescribeInstanceStatus",
          "ec2:DescribeInstanceTypeOfferings",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeLaunchTemplates",
          "ec2:DescribePlacementGroups",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets",
          "ec2:DescribeAvailabilityZones",
          "ec2:DescribeVpcs",
          "ec2:DescribeSpotPriceHistory"
          
        ]

        Resource = "*"

        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = var.region
          }
        }
      },

      # AMI discovery
      {
        Effect = "Allow"
        Action = "ssm:GetParameter"

        Resource = "arn:${data.aws_partition.current.partition}:ssm:${var.region}::parameter/aws/service/*"
      },

      # Pricing information
      {
        Effect = "Allow"
        Action = "pricing:GetProducts"
        Resource = "*"
      }
    ]
  })
}

# --------------------------------------------------
# 5. ATTACH POLICIES TO CONTROLLER ROLE
# --------------------------------------------------

resource "aws_iam_role_policy_attachment" "controller_policies" {
  for_each = {
    node_lifecycle = aws_iam_policy.node_lifecycle.arn
    iam_integration = aws_iam_policy.iam_integration.arn
    eks_integration = aws_iam_policy.eks_integration.arn
    resource_discovery = aws_iam_policy.resource_discovery.arn
  }

  role       = aws_iam_role.controller.name
  policy_arn = each.value
}
