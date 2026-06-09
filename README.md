# Nexus Tasks 🚀  

## Cloud-Native TODO Application with AWS, Docker, Terraform \& GitLab CI/CD

A production-ready, cloud-native TODO application demonstrating modern DevOps and cloud engineering practices. The project uses **Node.js**, **MySQL**, **Docker**, **Terraform**, **AWS ECS Fargate**, and **GitLab CI/CD** to provide an automated deployment pipeline with scalable infrastructure.

\---

# 🎯 Overview

Nexus Tasks is a full-stack TODO application designed to showcase:

* Infrastructure as Code (Terraform)
* Containerization (Docker)
* AWS Cloud Deployment
* CI/CD Automation
* Load Balancing
* Database Integration
* Auto Scaling
* Cloud Monitoring

\---

# ✨ Features

## Application

* Create TODO tasks
* Retrieve tasks
* Update task status
* Delete tasks
* Health check endpoint

## Infrastructure

* AWS ECS Fargate
* Amazon RDS MySQL
* Application Load Balancer
* Amazon ECR
* AWS Secrets Manager
* CloudWatch Logging
* Auto Scaling

## DevOps

* Dockerized application
* Terraform-managed infrastructure
* GitLab CI/CD
* Rolling deployments
* Zero downtime updates

\---

# 🛠 Technology Stack

|Category|Technology|
|-|-|
|Backend|Node.js + Express|
|Database|MySQL 8|
|Frontend|HTML/CSS/JavaScript|
|Containers|Docker|
|Orchestration|AWS ECS Fargate|
|Database Hosting|Amazon RDS|
|Registry|Amazon ECR|
|Infrastructure|Terraform|
|CI/CD|GitLab Pipelines|
|Monitoring|CloudWatch|
|Load Balancer|AWS ALB|

\---

# 🏗 Architecture

```text
Internet
    |
    v
Application Load Balancer
    |
    v
ECS Fargate Tasks
    |
    v
Amazon RDS MySQL

GitLab CI/CD
    |
    v
Amazon ECR
    |
    v
Rolling ECS Deployments
```

\---

# 📁 Project Structure

```text
todo-app/
├── app/
├── terraform/
├── docker-compose.yml
├── .gitlab-ci.yml
└── README.md
```

\---

# 🚀 Quick Start

## Local Development

```bash
docker compose up --build
```

Open:
http://localhost:3000

## Deploy to AWS

```bash
terraform init
terraform apply
```

\---

# 🔄 CI/CD Pipeline

Developer Push
→ GitLab CI
→ Build Docker Image
→ Push to Amazon ECR
→ Register ECS Task
→ Rolling Deployment

\---

# 📈 Auto Scaling

* Desired Tasks: 1
* Maximum Tasks: 3
* CPU Threshold: 50%

\---

# 📊 Monitoring

* CloudWatch Logs
* ECS Metrics
* ALB Health Checks

Useful command:

```bash
aws logs tail /ecs/nexus-tasks --follow
```

\---

# 💰 Estimated Cost

|Resource|Monthly|
|-|-|
|ECS|\~$9|
|RDS|\~$14|
|ALB|\~$18|
|NAT Gateway|\~$32|
|ECR|\~$0.10|
|CloudWatch|\~$3|

Estimated Total: **\~$76/month**

\---

# 🎓 Skills Demonstrated

* AWS ECS Fargate
* Amazon RDS
* Docker
* Terraform
* GitLab CI/CD
* Infrastructure as Code
* Auto Scaling
* Cloud Monitoring
* Production Deployments



