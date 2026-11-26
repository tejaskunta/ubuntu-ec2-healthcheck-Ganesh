# Automated Linux Health Check Assignment
## Candidate Information
- **Name**: Ganesh Tejas Kunta
- **Assessment Objective**: Deploy an automated metrics parser script mapping system health, security contexts, and underlying cloud constraints on an AWS Ubuntu platform.
## Architecture Details
- **Compute Provider**: AWS EC2 (t2.micro/t3.micro Instance)
- **Operating System**: Ubuntu Server 24.04 LTS
- **Access Control Policies**: IAM instance profile leveraging custom AWS EC2 security roles without static environment keys.
- **Inbound Security Constraints**: Port 22 limited to candidate's public IP range.
## Security Precautions
No structural .pem access keys, internal credentials, passwords, or programmatic API platform tokens have been pushed or staged to version tracking layers.
