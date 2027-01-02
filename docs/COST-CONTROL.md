# AWS Cost Control and Resource Cleanup

## 1. Project Objective

This project uses AWS for practical DevOps and Platform Engineering
learning while keeping infrastructure costs as low as possible.

## 2. AWS Configuration

- AWS Region: us-east-1
- Use free-tier eligible resources or available AWS credits where possible.
- Review estimated costs before provisioning resources.
- Configure AWS Budget alerts before creating infrastructure.

## 3. Infrastructure Lifecycle

All temporary AWS infrastructure must be destroyed at the end
of each practical session.

Lifecycle:

1. Review Terraform configuration.
2. Run terraform plan.
3. Review the resources and estimated costs.
4. Apply only after approval.
5. Complete the practical exercise.
6. Run terraform plan -destroy.
7. Review and execute terraform destroy.
8. Verify that temporary resources are removed.

## 4. Cost-Sensitive Resources

Pay special attention to:

- Amazon EKS clusters
- EC2 instances
- EBS volumes and snapshots
- Load balancers
- NAT Gateways
- Public IPv4 addresses
- ECR image storage
- CloudWatch logs

## 5. Important Rules

- Never provision AWS infrastructure without reviewing the plan.
- Never commit AWS credentials or secrets to GitHub.
- Use GitHub Actions with AWS OIDC authentication.
- Keep Terraform state and project source code.
- Verify AWS resources after every cleanup.
- Do not assume Terraform destroy removes resources
  that are not managed in its state.

## 6. Project Principle

Learn by building, testing, understanding, and cleaning up.

Minimize unnecessary AWS spending throughout the project.