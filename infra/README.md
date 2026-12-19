# Terraform Infrastructure

Terraform is organized into reusable modules and an environment root under `environments/dev`. No resources are defined or deployed yet. Add infrastructure in the order described in [the AWS practice sequence](../docs/runbooks/aws-practice-sequence.md).

Keep backend configuration, variable values, state, and plans out of Git. Review every plan, identity policy, network path, and cost before applying it. Do not use credentials or resource identifiers copied from another account or project.
