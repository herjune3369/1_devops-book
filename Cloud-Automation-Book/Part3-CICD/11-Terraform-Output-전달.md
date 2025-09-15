

# 11. Terraform Output 전달

## 11.1 EC2 IP, RDS Endpoint 자동 추출

### 왜 Output이 필요한가

- 지금까지는 `inventory.ini`에 EC2 퍼블릭 IP를 직접 작성해야 했다.
    
- RDS Endpoint도 AWS 콘솔에 들어가 확인한 뒤 수동 입력해야 했다.
    
- 서버를 다시 만들 때마다 IP가 달라지므로 매번 업데이트해야 하는 번거로움이 있었다.
    

Terraform의 **output** 구문을 활용하면, 인프라가 생성될 때 자동으로 EC2와 RDS 정보를 추출할 수 있다.  
→ GitHub Actions Workflow에서 이 Output 값을 받아 Ansible에 바로 넘기면, **완전 자동 배포**가 가능해진다.

---

### 아키텍처 개념

```
[Terraform]
   └── output.tf
        ↓ EC2 IP, RDS Endpoint 추출
[GitHub Actions]
   └── terraform output -json
        ↓
[Ansible Playbook]
   └── Inventory 동적 생성
   └── DB Endpoint 변수 자동 주입
```

---

### 코드 예시

#### Terraform Output 정의 (`outputs.tf`)

```hcl
# EC2 퍼블릭 IP 출력
output "ec2_public_ip" {
  value = aws_instance.web[0].public_ip
}

# RDS 엔드포인트 출력
output "rds_endpoint" {
  value = aws_db_instance.mysql.endpoint
}
```

---

#### GitHub Actions Workflow (출력 값 전달)

```yaml
name: Deploy with Terraform Outputs

on:
  push:
    branches:
      - main

jobs:
  terraform:
    runs-on: ubuntu-latest
    outputs:
      ec2_ip: ${{ steps.get_output.outputs.ec2_ip }}
      rds_endpoint: ${{ steps.get_output.outputs.rds_endpoint }}
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Set up Terraform
        uses: hashicorp/setup-terraform@v2

      - name: Terraform Init & Apply
        run: terraform init && terraform apply -auto-approve
        working-directory: ./terraform
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}

      - name: Get Terraform Outputs
        id: get_output
        run: |
          echo "ec2_ip=$(terraform output -raw ec2_public_ip)" >> $GITHUB_OUTPUT
          echo "rds_endpoint=$(terraform output -raw rds_endpoint)" >> $GITHUB_OUTPUT
        working-directory: ./terraform

  ansible:
    runs-on: ubuntu-latest
    needs: terraform
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Install Ansible
        run: sudo apt update && sudo apt install -y ansible

      - name: Generate Dynamic Inventory
        run: |
          echo "[web]" > inventory.ini
          echo "${{ needs.terraform.outputs.ec2_ip }} ansible_user=ubuntu ansible_ssh_private_key_file=./terraform-key.pem" >> inventory.ini
          echo "[db]" >> inventory.ini
          echo "rds ansible_host=${{ needs.terraform.outputs.rds_endpoint }}" >> inventory.ini

      - name: Run Ansible Playbook
        run: ansible-playbook -i inventory.ini ansible/flask-db-playbook.yml
        env:
          DB_PASSWORD: ${{ secrets.DB_PASSWORD }}
```

---

### Playbook에서 RDS Endpoint 사용

`ansible/flask-db-playbook.yml`

```yaml
- name: Deploy Flask App
  hosts: web
  become: true
  vars:
    db_user: admin
    db_password: "{{ lookup('env','DB_PASSWORD') }}"
    db_name: testdb
    db_host: "{{ hostvars['rds']['ansible_host'] }}"
    app_port: 5000

  tasks:
    - name: Deploy Flask app template
      template:
        src: templates/app.py.j2
        dest: /home/ubuntu/flask-app/app.py
```

---

### 실습 절차

1. Terraform 코드에 `outputs.tf` 추가 → EC2 IP, RDS 엔드포인트 출력.
    
2. GitHub Actions Workflow에서 `terraform output` 실행 후 GitHub Outputs에 저장.
    
3. Ansible Job에서 이 값을 읽어 Inventory와 Playbook 변수에 전달.
    
4. main 브랜치에 Push → Actions 실행 → Flask 앱이 자동으로 DB와 연결됨.
    

---

### 문제 해결

- **terraform output: No value for output found**  
    → `outputs.tf`에 정의되지 않았거나 이름 오타.
    
- **Ansible: could not resolve host rds**  
    → Inventory에서 `rds` 그룹/호스트 정의가 누락되었는지 확인.
    
- **Permission denied (publickey)**  
    → EC2 Inventory 생성 시 `ansible_ssh_private_key_file` 경로 확인.
    

---

### 학습 정리

- Terraform Output을 사용하면 인프라 생성 후 IP, 엔드포인트를 자동 추출할 수 있다.
    
- GitHub Actions Job 간 Output 전달(`needs.terraform.outputs.변수명`)로 값을 공유한다.
    
- Ansible Inventory를 동적으로 생성하면 수동 관리가 필요 없다.
    
- 이제 “인프라 → 애플리케이션 → DB”까지 완전 자동화된 파이프라인이 구축된다.
    

---

### 연습 문제

1. Terraform Output에 ALB DNS 이름을 추가하고, Ansible 실행 후 최종 접속 URL을 로그에 출력하도록 수정해보라.
    
2. 여러 개의 EC2를 생성할 때 `public_ip`를 리스트로 출력하고, Ansible Inventory에 자동으로 반영되도록 개선해보라.
    
3. Output 값을 GitHub Actions Artifact(`upload-artifact`)로 저장해, 나중에 별도로 다운로드할 수 있게 만들어보라.
    

---

# 11. Terraform Output 전달

## 11.2 Ansible 변수 전달

### 왜 Ansible 변수 전달이 필요한가

Terraform Output을 통해 인프라 정보(예: EC2 IP, RDS Endpoint)를 얻었다고 해도, 단순히 Inventory에 넣는 것만으로는 부족하다.

- Flask 앱의 `app.py`는 DB 주소, 사용자, 비밀번호 같은 **환경 변수**가 필요하다.
    
- 이 값들을 **Ansible Playbook의 변수**로 주입해야 앱이 정상적으로 동작한다.
    
- GitHub Actions가 Terraform → Ansible 간 값을 전달해주면, 완전히 자동화된 배포가 가능하다.
    

즉, 이번 절의 목표는 **Terraform Output → GitHub Actions → Ansible 변수 → Flask 앱 반영**의 자동화 흐름을 완성하는 것이다.

---

### 아키텍처 개요

```
[Terraform Output]
   ├── ec2_public_ip
   └── rds_endpoint
        ↓ (GitHub Actions Output 전달)
[Ansible Playbook]
   └── vars:
        db_host = rds_endpoint
        db_user = admin
        db_password = ${{ secrets.DB_PASSWORD }}
        app_port = 5000
        ↓
[EC2 Flask App]
   └── app.py.j2 (템플릿 치환 후 실행)
```

---

### 코드 예시

#### 1. Terraform Outputs (`outputs.tf`)

```hcl
output "ec2_public_ip" {
  value = aws_instance.web[0].public_ip
}

output "rds_endpoint" {
  value = aws_db_instance.mysql.endpoint
}
```

---

#### 2. GitHub Actions Workflow (`.github/workflows/deploy.yml`)

```yaml
name: Deploy App with Terraform Outputs

on:
  push:
    branches:
      - main

jobs:
  terraform:
    runs-on: ubuntu-latest
    outputs:
      ec2_ip: ${{ steps.get_output.outputs.ec2_ip }}
      rds_endpoint: ${{ steps.get_output.outputs.rds_endpoint }}
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Set up Terraform
        uses: hashicorp/setup-terraform@v2

      - name: Terraform Init & Apply
        run: terraform init && terraform apply -auto-approve
        working-directory: ./terraform
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}

      - name: Get Terraform Outputs
        id: get_output
        run: |
          echo "ec2_ip=$(terraform output -raw ec2_public_ip)" >> $GITHUB_OUTPUT
          echo "rds_endpoint=$(terraform output -raw rds_endpoint)" >> $GITHUB_OUTPUT
        working-directory: ./terraform

  ansible:
    runs-on: ubuntu-latest
    needs: terraform
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Install Ansible
        run: sudo apt update && sudo apt install -y ansible

      - name: Generate Inventory
        run: |
          echo "[web]" > inventory.ini
          echo "${{ needs.terraform.outputs.ec2_ip }} ansible_user=ubuntu ansible_ssh_private_key_file=./terraform-key.pem" >> inventory.ini

      - name: Run Ansible Playbook
        run: |
          ansible-playbook -i inventory.ini ansible/flask-db-playbook.yml \
            -e "db_host=${{ needs.terraform.outputs.rds_endpoint }}" \
            -e "db_user=admin" \
            -e "db_password=${{ secrets.DB_PASSWORD }}" \
            -e "db_name=testdb" \
            -e "app_port=5000"
```

---

#### 3. Ansible Playbook (`ansible/flask-db-playbook.yml`)

```yaml
- name: Deploy Flask App with Variables
  hosts: web
  become: true
  vars:
    db_user: "{{ db_user }}"
    db_password: "{{ db_password }}"
    db_name: "{{ db_name }}"
    db_host: "{{ db_host }}"
    app_port: "{{ app_port }}"

  tasks:
    - name: Install required packages
      apt:
        name: [python3, python3-pip, default-libmysqlclient-dev]
        state: present
        update_cache: yes

    - name: Install Python packages
      pip:
        name: [flask, mysql-connector-python]

    - name: Deploy Flask app template
      template:
        src: templates/app.py.j2
        dest: /home/ubuntu/flask-app/app.py
        owner: ubuntu
        group: ubuntu
        mode: '0644'
      notify: Restart Flask
```

---

#### 4. Flask 템플릿 (`templates/app.py.j2`)

```python
from flask import Flask, request
import mysql.connector

app = Flask(__name__)

db = mysql.connector.connect(
    host="{{ db_host }}",
    user="{{ db_user }}",
    password="{{ db_password }}",
    database="{{ db_name }}"
)

@app.route("/")
def index():
    return "Hello from {{ db_host }} on port {{ app_port }}!"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port={{ app_port }})
```

---

### 실습 절차

1. Terraform `outputs.tf`에 EC2 IP와 RDS 엔드포인트 정의.
    
2. GitHub Actions Workflow에서 `terraform output`을 실행해 값 추출.
    
3. Ansible 실행 시 `-e` 옵션으로 변수 전달 (`db_host`, `db_user`, `db_password`, `app_port`).
    
4. Flask 템플릿(`app.py.j2`)에서 변수를 참조하도록 구성.
    
5. main 브랜치에 Push → GitHub Actions 실행 → 최종 앱 접속 확인.
    

---

### 문제 해결

- **db_host 변수가 없음**  
    → Playbook 실행 시 `-e` 옵션에 변수를 전달했는지 확인.
    
- **app.py 템플릿 치환 실패**  
    → Jinja2 문법(`{{ var }}`) 오타 점검.
    
- **Flask 실행 포트 충돌**  
    → `app_port` 변수를 변경하고 Security Group에 해당 포트를 열었는지 확인.
    

---

### 학습 정리

- Terraform Output은 인프라 정보를 자동 추출할 수 있다.
    
- GitHub Actions는 이 Output을 Ansible 변수로 전달할 수 있다.
    
- Ansible은 `-e` 옵션으로 외부 변수를 Playbook에 주입한다.
    
- 이 흐름을 통해 “인프라 정보 → 앱 환경 변수”까지 완전히 자동화된다.
    

---

### 연습 문제

1. Terraform Output에 ALB DNS를 추가하고, Ansible 실행 후 최종 URL을 GitHub Actions 로그에 출력해보라.
    
2. Ansible Playbook에 `env` 변수를 추가해, `dev`와 `prod` 환경을 다르게 구성하도록 수정하라.
    
3. Flask 템플릿을 확장해 DB 연결 정보와 실행 포트를 HTML 페이지로 표시되게 해보라.
    

---

👉 교수님, 이렇게 하면 **11.2 Ansible 변수 전달**도 책식 서술로 완성됩니다.  
다음은 **12.1 CI/CD 파이프라인 완성 (코드 수정 → 자동 배포)**으로 이어가시겠습니까?