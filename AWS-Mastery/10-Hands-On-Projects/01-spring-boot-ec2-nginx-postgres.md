# Project 1: Deploy a Dockerized Spring Boot App on EC2 + Nginx + HTTPS + PostgreSQL

## Objective
Learn the foundational AWS primitives hands-on (EC2, IAM Instance Profile with IMDSv2, Security Groups, Nginx reverse proxy, HTTPS, RDS PostgreSQL) before graduating to ECS Fargate.

---

## Architecture
```text
Client (HTTPS 443) -> [ec2-sg: 443, 80] -> Nginx -> localhost:8080 (Spring Boot Docker) -> [rds-sg: 5432 from ec2-sg] -> RDS PostgreSQL
```

---

## Step-by-Step Build

### 1. Security Groups & IAM
1. Create `ec2-app-sg`:
   - Inbound `TCP 443` and `80` from `0.0.0.0/0`.
   - **No SSH (`22`) from `0.0.0.0/0`!** Attach `AmazonSSMManagedInstanceCore` to the EC2 IAM Role and connect securely via **AWS Systems Manager Session Manager** (`aws ssm start-session --target i-...`).
2. Create `rds-db-sg`:
   - Inbound `TCP 5432` **ONLY from `Source: ec2-app-sg`** (`publicly_accessible = false`).
3. Enforce **IMDSv2** (`HttpTokens = required`) on the EC2 instance.

### 2. Provision RDS PostgreSQL (`db.t4g.micro`, Free Tier / Sandbox)
- Store credentials in SSM Parameter Store (`/dev/orders/db_url`, `/dev/orders/db_pass` as `SecureString`).

### 3. Nginx Reverse Proxy + Let's Encrypt HTTPS (`/etc/nginx/conf.d/app.conf`)
```nginx
server {
    listen 80;
    server_name api.yourdomain.com;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl http2;
    server_name api.yourdomain.com;

    ssl_certificate     /etc/letsencrypt/live/api.yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/api.yourdomain.com/privkey.pem;

    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

### 4. Run Spring Boot Container via SSM
```bash
# Fetch DB password at boot without baking it into Dockerfile
DB_PASS=$(aws ssm get-parameter --name /dev/orders/db_pass --with-decryption --query Parameter.Value --output text)

docker run -d --name order-api --restart unless-stopped \
  -p 127.0.0.1:8080:8080 \
  -e SPRING_DATASOURCE_URL="jdbc:postgresql://<rds-endpoint>:5432/orders" \
  -e SPRING_DATASOURCE_USERNAME="appuser" \
  -e SPRING_DATASOURCE_PASSWORD="$DB_PASS" \
  order-service:1.0.0
```

## Verification Checklist
- `curl -i https://api.yourdomain.com/actuator/health` returns `200 OK`.
- `psql` from the public internet to `<rds-endpoint>:5432` times out (isolated!).
- `aws ssm start-session` connects without port 22 open.
