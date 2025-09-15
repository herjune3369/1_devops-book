


# 10. Terraform + Ansible 연동

## 10.1 GitHub Secrets 설정

### 왜 Secrets이 필요한가

CI/CD 파이프라인에서 가장 중요한 문제 중 하나는 **보안**이다.

- AWS 키를 코드에 하드코딩하면, 레포지토리가 공개될 경우 즉시 유출된다.
    
- DB 비밀번호, API Key, 토큰 등 민감한 정보는 GitHub 저장소에 절대 직접 넣어서는 안 된다.
    
- GitHub Actions는 **Secrets** 기능을 제공해 안전하게 관리할 수 있다.
    

즉, **코드에는 변수를 남기고 실제 값은 GitHub Secrets에서 불러오는 구조**로 가야 한다.

---

### GitHub Secrets 개념

- **Secrets**: GitHub 저장소(Settings → Secrets → Actions)에서 관리하는 암호화된 환경 변수.
    
- 워크플로우 실행 시 자동으로 런너에 주입된다.
    
- 저장 후 다시 조회할 수 없으며, 워크플로우 로그에도 값이 노출되지 않는다.
    

---

### 아키텍처 개요

```
[GitHub Repository]
   └── .github/workflows/deploy.yml
        ↓ GitHub Secrets (AWS Key, DB 비밀번호)
        ↓
[GitHub Actions Runner]
   └── terraform apply (AWS 자격증명 사용)
   └── ansible-playbook (DB 비밀번호 전달)
```

---

### Secrets 등록 절차

1. GitHub Repository → **Settings** 클릭
    
2. 왼쪽 메뉴에서 **Secrets and variables → Actions** 선택
    
3. **New repository secret** 클릭
    
4. 예시 등록:
    
    - `AWS_ACCESS_KEY_ID` → AWS 액세스 키
        
    - `AWS_SECRET_ACCESS_KEY` → AWS 시크릿 키
        
    - `DB_PASSWORD` → 데이터베이스 비밀번호
        

---

### 코드 예시

#### `.github/workflows/deploy.yml`

```yaml
name: Deploy Flask App with Secrets

on:
  push:
    branches:
      - main

jobs:
  terraform:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Set up Terraform
        uses: hashicorp/setup-terraform@v2

      - name: Terraform Init
        run: terraform init

      - name: Terraform Apply
        run: terraform apply -auto-approve
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}

  ansible:
    runs-on: ubuntu-latest
    needs: terraform
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Install Ansible
        run: sudo apt update && sudo apt install -y ansible

      - name: Run Ansible Playbook
        run: ansible-playbook -i inventory.ini flask-db-playbook.yml
        env:
          DB_PASSWORD: ${{ secrets.DB_PASSWORD }}
```

---

### 코드 해설

1. **Terraform Job**
    
    - AWS Key를 `env`로 전달받아 인증.
        
    - 키는 코드에 직접 기록되지 않고 GitHub Secrets에서 가져온다.
        
2. **Ansible Job**
    
    - DB 비밀번호를 `DB_PASSWORD` 환경 변수로 주입.
        
    - Playbook에서 `{{ lookup('env','DB_PASSWORD') }}` 식으로 불러올 수 있다.
        

---

### Playbook에서 Secrets 사용

#### `flask-db-playbook.yml`

```yaml
- name: Deploy Flask with Secrets
  hosts: web
  become: true
  vars:
    db_user: admin
    db_password: "{{ lookup('env','DB_PASSWORD') }}"
    db_name: testdb

  tasks:
    - name: Deploy Flask app template
      template:
        src: templates/app.py.j2
        dest: /home/ubuntu/flask-app/app.py
```

→ Ansible은 `lookup('env', '변수명')`을 통해 GitHub Actions에서 전달한 환경 변수를 사용할 수 있다.

---

### 실습 절차

1. GitHub Repository Settings → Secrets 등록 (AWS Key, DB Password).
    
2. Workflow 파일(`deploy.yml`)에서 Secrets 불러오기(`secrets.AWS_ACCESS_KEY_ID`).
    
3. Playbook에서 환경 변수(`lookup('env','DB_PASSWORD')`)로 불러오기.
    
4. main 브랜치에 Push → Actions 실행 → Terraform + Ansible 자동 실행.
    

---

### 문제 해결

- **InvalidClientTokenId 에러**  
    → AWS Key가 잘못되었거나 권한이 부족한 경우. IAM 사용자 권한 확인.
    
- **DB Connection Refused**  
    → DB 비밀번호가 틀리거나 Ansible에서 환경 변수가 전달되지 않은 경우.  
    → Playbook에 `debug: var=db_password`를 추가해 값이 주입되는지 확인.
    
- **Secrets undefined 에러**  
    → Workflow에서 `${{ secrets.변수명 }}` 오타 여부 점검.
    

---

### 학습 정리

- GitHub Secrets은 CI/CD에서 **민감한 정보를 안전하게 관리하는 핵심 기능**이다.
    
- Terraform에는 AWS Key, Ansible에는 DB 비밀번호를 Secrets로 전달할 수 있다.
    
- 코드에는 민감 정보가 전혀 노출되지 않으며, 보안성을 확보할 수 있다.
    

---

### 연습 문제

1. `AWS_REGION`을 Secrets로 등록해, Terraform에서 `provider "aws"`의 region 값을 Secrets에서 불러오도록 수정하라.
    
2. Ansible Playbook에 `{{ lookup('env','API_KEY') }}`를 추가해, 외부 API 키를 Secrets로 전달하고 Flask 앱에서 출력되도록 해보라.
    
3. Push 이벤트 대신 `workflow_dispatch` 이벤트를 추가해, 수동으로 Workflow를 실행해 Secrets이 정상 동작하는지 확인하라.
    


---

# 10. Terraform + Ansible 연동

## 10.2 Terraform 배포 자동화

### 왜 Terraform 배포 자동화가 중요한가

지금까지 Terraform은 로컬 환경에서 `terraform init → plan → apply` 명령을 수동으로 실행했다. 그러나 운영 환경에서는 이런 방식이 여러 문제를 만든다.

- **사람마다 다른 환경**에서 실행 → 오류 발생 가능
    
- **여러 명이 동시에 배포** → 충돌 위험
    
- **배포 이력 관리 어려움** → 언제 누가 실행했는지 불분명
    

GitHub Actions에 Terraform을 연동하면 다음과 같은 장점이 있다.

- main 브랜치에 코드가 합쳐지면 자동 배포 → **일관성 보장**
    
- GitHub Secrets으로 인증 정보 안전 관리 → **보안 강화**
    
- Actions 로그를 통해 **배포 이력 관리** 가능
    

---

### 아키텍처 개요

```
[GitHub Repository]
   └── .github/workflows/deploy.yml
        ↓ Event: push (main)
   └── Job: terraform
        └── Step: terraform init
        └── Step: terraform plan
        └── Step: terraform apply
        ↓
[AWS Cloud]
   └── VPC, EC2, RDS, ALB 자동 생성
```

---

### 코드 예시

#### `.github/workflows/deploy.yml` (Terraform 부분)

```yaml
name: Deploy Infrastructure

on:
  push:
    branches:
      - main

jobs:
  terraform:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v3

      - name: Set up Terraform
        uses: hashicorp/setup-terraform@v2

      - name: Terraform Init
        run: terraform init
        working-directory: ./terraform

      - name: Terraform Plan
        run: terraform plan -out=tfplan
        working-directory: ./terraform
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}

      - name: Terraform Apply
        run: terraform apply -auto-approve tfplan
        working-directory: ./terraform
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
```

---

### 코드 해설

1. **Terraform Setup**
    
    - `hashicorp/setup-terraform@v2` 액션으로 Terraform 설치.
        
2. **Terraform Init**
    
    - `terraform` 디렉토리에서 초기화(`terraform init`).
        
3. **Terraform Plan**
    
    - `terraform plan -out=tfplan` → 배포 계획을 미리 계산해 `tfplan` 파일로 저장.
        
4. **Terraform Apply**
    
    - 계획된 내용을 자동으로 적용(`-auto-approve`).
        
    - AWS 자격 증명은 GitHub Secrets에서 불러온다.
        

---

### 실습 절차

1. Terraform 코드 준비
    
    - `terraform/` 디렉토리에 `main.tf`, `variables.tf` 등 구성.
        
2. GitHub Actions Workflow 작성
    
    ```bash
    mkdir -p .github/workflows
    nano .github/workflows/deploy.yml
    ```
    
3. AWS 인증 정보 등록
    
    - GitHub Repository → Settings → Secrets
        
    - `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` 등록
        
4. main 브랜치에 Push
    
    ```bash
    git add .
    git commit -m "Add Terraform workflow"
    git push origin main
    ```
    
5. GitHub Actions → `Deploy Infrastructure` 실행 로그 확인
    

---

### 문제 해결

- **Error: No such file or directory: terraform**  
    → `working-directory` 지정 확인. (`./terraform`)
    
- **InvalidClientTokenId**  
    → AWS Key 잘못됨. IAM 사용자 권한 확인.
    
- **State 충돌**  
    → 원격 State(S3 + DynamoDB) 사용 필요. (13장에서 다룸)
    

---

### 학습 정리

- Terraform 배포를 GitHub Actions에 올리면 **사람이 직접 실행하지 않아도 자동 배포**가 가능하다.
    
- Secrets을 통해 AWS 인증 정보를 안전하게 관리한다.
    
- Plan → Apply 과정을 자동화하여 일관성과 추적성을 확보한다.
    

---

### 연습 문제

1. `terraform plan` 단계에서 `-detailed-exitcode` 옵션을 추가해, 변경 사항이 있을 때만 Apply가 실행되도록 수정하라.
    
2. Terraform 로그를 GitHub Actions 아티팩트로 저장해, 나중에 다운로드할 수 있도록 구성해보라.
    
3. Terraform 백엔드를 S3 + DynamoDB로 전환해, 팀 협업 환경에서 충돌 없이 사용할 수 있도록 확장해보라.
    

---

# 10. Terraform + Ansible 연동

## 10.3 Ansible 앱 배포 자동화

### 왜 Ansible 자동화까지 확장해야 하는가

Terraform은 **서버를 만드는 일**을 담당한다. 하지만 서버가 생성된 직후에는 **빈 머신**일 뿐이다.

- Python, Flask, MySQL Connector 등 패키지가 설치되지 않았다.
    
- 앱 소스 코드(app.py)가 올라가 있지 않다.
    
- 실행 프로세스(Flask 서버)도 돌고 있지 않다.
    

즉, Terraform만으로는 “빈 집”을 지은 것과 같다.  
Ansible을 추가하면, 그 집 안에 필요한 가구(앱, DB 설정, 서비스)를 채워 넣을 수 있다.

---

### 아키텍처 개요

```
[GitHub Repository]
   └── .github/workflows/deploy.yml
        ├── Job 1: Terraform (인프라 자동 배포)
        └── Job 2: Ansible (앱 자동 배포)
             ↓
[AWS Cloud]
   └── EC2 (Flask + DB 연결)
   └── RDS (MySQL)
   └── ALB (트래픽 분산)
```

- Terraform Job이 끝나면 EC2, RDS, ALB가 준비된다.
    
- Ansible Job이 이어서 실행되며, Flask 앱이 EC2에 배포된다.
    
- 최종적으로 ALB DNS로 접속 시 애플리케이션이 동작한다.
    

---

### 코드 예시

#### `.github/workflows/deploy.yml` (Ansible Job 추가)

```yaml
name: Deploy Infrastructure and App

on:
  push:
    branches:
      - main

jobs:
  terraform:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Set up Terraform
        uses: hashicorp/setup-terraform@v2

      - name: Terraform Init
        run: terraform init
        working-directory: ./terraform

      - name: Terraform Apply
        run: terraform apply -auto-approve
        working-directory: ./terraform
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}

  ansible:
    runs-on: ubuntu-latest
    needs: terraform   # Terraform이 끝난 후 실행
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Install Ansible
        run: sudo apt update && sudo apt install -y ansible

      - name: Run Ansible Playbook
        run: ansible-playbook -i inventory.ini ansible/flask-db-playbook.yml
        env:
          DB_PASSWORD: ${{ secrets.DB_PASSWORD }}
```

---

### Ansible Playbook (`ansible/flask-db-playbook.yml`)

```yaml
- name: Deploy Flask App with DB
  hosts: web
  become: true
  vars:
    db_user: admin
    db_password: "{{ lookup('env','DB_PASSWORD') }}"
    db_name: testdb
    app_port: 5000

  tasks:
    - name: Install required packages
      apt:
        name: [python3, python3-pip, default-libmysqlclient-dev]
        state: present
        update_cache: yes

    - name: Install Python packages
      pip:
        name: [flask, mysql-connector-python]

    - name: Create app directory
      file:
        path: /home/ubuntu/flask-app
        state: directory
        owner: ubuntu
        group: ubuntu

    - name: Deploy Flask app
      template:
        src: templates/app.py.j2
        dest: /home/ubuntu/flask-app/app.py
        owner: ubuntu
        group: ubuntu
        mode: '0644'
      notify: Restart Flask
```

---

### Handler (`ansible/roles/web/handlers/main.yml`)

```yaml
- name: Restart Flask
  shell: |
    pkill -f "python3 /home/ubuntu/flask-app/app.py" || true
    nohup python3 /home/ubuntu/flask-app/app.py > /home/ubuntu/flask-app/flask.log 2>&1 &
```

---

### 실습 절차

1. **저장소에 Ansible 코드 추가**
    
    - `ansible/` 디렉토리 생성
        
    - `flask-db-playbook.yml`과 `templates/app.py.j2` 준비
        
2. **GitHub Secrets 등록**
    
    - `DB_PASSWORD` 등록
        
    - AWS Key는 이미 10.1에서 등록됨
        
3. **Workflow 파일 수정**
    
    - `terraform` Job 뒤에 `ansible` Job을 추가
        
    - `needs: terraform`으로 실행 순서 보장
        
4. **코드 Push 및 실행 확인**
    
    ```bash
    git add .
    git commit -m "Add Ansible app deployment"
    git push origin main
    ```
    
5. **결과 확인**
    
    - GitHub Actions 로그에서 Terraform → Ansible 순서대로 실행 확인
        
    - ALB DNS로 접속 → Flask 앱 정상 동작 여부 확인
        

---

### 문제 해결

- **Ansible 접속 실패 (Permission denied)**  
    → Inventory 파일의 SSH Key 경로 확인, Security Group에서 22번 포트 확인.
    
- **DB 연결 실패**  
    → `DB_PASSWORD` Secrets가 Playbook에 정상 전달되었는지 `debug` 모듈로 확인.
    
- **Flask가 실행되지 않음**  
    → Handler 로그 점검. `pkill` 후 `nohup` 실행이 제대로 됐는지 확인.  
    → systemd 서비스 방식으로 바꾸면 더 안정적 (7.3에서 다룸).
    

---

### 학습 정리

- Terraform은 인프라, Ansible은 애플리케이션 → **두 도구의 결합이 CI/CD의 핵심**이다.
    
- GitHub Actions에서 Job을 분리해 실행 순서를 제어할 수 있다.
    
- Secrets을 통해 민감한 정보를 안전하게 주입한다.
    
- 최종적으로, Push 한 번으로 “인프라 + 앱”이 동시에 자동 배포된다.
    

---

### 연습 문제

1. Ansible Playbook에 `roles/db`를 추가해 DB 초기화(SQL 실행)를 자동화해보라.
    
2. Workflow에 `terraform plan` 단계에서 `if: github.event_name == 'pull_request'` 조건을 추가해, PR 시에는 Apply 없이 Plan만 실행되게 해보라.
    
3. ALB의 DNS를 Terraform Output으로 가져와, Ansible 실행이 끝난 뒤 최종 접속 URL을 GitHub Actions 로그에 출력해보라.
    

