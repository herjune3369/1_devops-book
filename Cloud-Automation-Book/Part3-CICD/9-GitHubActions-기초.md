
# 9. GitHub Actions 기초

## 9.1 Workflow, Event, Job, Step

### 왜 GitHub Actions를 사용하는가

DevOps의 최종 목적은 **사람이 직접 서버에 들어가 명령을 치지 않아도, 코드가 수정되면 자동으로 배포되는 것**이다.

- 개발자가 GitHub 저장소에 코드를 Push → 테스트 → 빌드 → 배포까지 자동 실행
    
- 인프라(Terraform), 애플리케이션(Ansible)까지 연동 가능
    
- 클라우드 서비스(AWS, GCP, Azure)와도 쉽게 연결
    

GitHub Actions는 GitHub 저장소와 밀접하게 통합되어 있기 때문에 **개인 프로젝트부터 기업 환경까지 표준 CI/CD 도구**로 자리잡고 있다.

---

### GitHub Actions의 4가지 핵심 개념

1. **Workflow**
    
    - 자동화의 최상위 개념.
        
    - `.github/workflows/` 폴더 안에 YAML 파일로 정의.
        
    - 예: `deploy.yml` → 코드 Push 시 Terraform → Ansible 배포 실행.
        
2. **Event**
    
    - 워크플로우를 **언제 실행할지**를 결정하는 트리거(trigger).
        
    - 대표적인 Event:
        
        - `push`: 코드가 저장소에 Push될 때
            
        - `pull_request`: PR이 생성될 때
            
        - `schedule`: 크론탭(Cron) 기반으로 주기 실행
            
    - 예: `on: push` → main 브랜치에 Push될 때 실행.
        
3. **Job**
    
    - 워크플로우 안에서 **작업 단위**.
        
    - 기본적으로 독립적인 VM(런너) 위에서 실행됨.
        
    - 예: `terraform_apply`, `ansible_deploy` 같은 Job을 분리 가능.
        
4. **Step**
    
    - Job 안에서 실행되는 **실제 명령 단계**.
        
    - 예:
        
        - `uses: actions/checkout@v3` → 저장소 코드 가져오기
            
        - `run: terraform init` → 셸 명령 실행
            

---

### 아키텍처 개념

```
[GitHub Repository]
   └── .github/workflows/deploy.yml
        ↓ Event: push (main branch)
   └── Job 1: Terraform
        └── Step: terraform init → plan → apply
   └── Job 2: Ansible
        └── Step: ansible-playbook 실행
        ↓
[AWS Cloud]
   └── EC2 + RDS + ALB 자동 배포
```

---

### 코드 예시

#### `.github/workflows/deploy.yml`

```yaml
name: Deploy Flask App

on:
  push:
    branches:
      - main   # main 브랜치에 Push될 때 실행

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

  ansible:
    runs-on: ubuntu-latest
    needs: terraform   # Terraform 실행 후 실행
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Install Ansible
        run: sudo apt update && sudo apt install -y ansible

      - name: Run Ansible Playbook
        run: ansible-playbook -i inventory.ini flask-db-playbook.yml
```

---

### 코드 해설

1. **on: push**
    
    - main 브랜치에 코드가 Push되면 Workflow 실행.
        
2. **jobs: terraform**
    
    - Terraform을 설치하고 `terraform init → apply` 실행.
        
    - AWS 리소스(VPC, EC2, RDS, ALB)를 생성한다.
        
3. **jobs: ansible**
    
    - Terraform Job이 끝난 뒤(`needs: terraform`) 실행.
        
    - EC2에 Flask + DB 연결 애플리케이션을 배포한다.
        

---

### 실습 절차

1. GitHub 저장소에 `.github/workflows/deploy.yml` 파일 추가.
    
    ```bash
    mkdir -p .github/workflows
    nano .github/workflows/deploy.yml
    ```
    
2. AWS 인증 정보 등록
    
    - GitHub Repository → Settings → Secrets → Actions
        
    - `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` 추가
        
3. main 브랜치에 코드 Push
    
    ```bash
    git add .
    git commit -m "Add deploy workflow"
    git push origin main
    ```
    
4. GitHub Actions 실행 확인
    
    - GitHub 저장소 → Actions 탭 → `Deploy Flask App` Workflow 실행 로그 확인
        

---

### 문제 해결

- **Error: AWS credentials not found**  
    → GitHub Secrets에 AWS 키가 등록되지 않았을 때 발생.
    
- **Terraform state 충돌**  
    → 여러 워크플로우가 동시에 실행될 경우 발생 → S3 + DynamoDB 원격 State로 관리 필요.
    
- **Ansible 접속 실패**  
    → Inventory 파일 내 SSH 키 경로 또는 보안 그룹(22번 포트) 확인.
    

---

### 학습 정리

- GitHub Actions는 Workflow → Event → Job → Step 구조로 동작한다.
    
- Terraform과 Ansible을 각각 Job으로 실행하면 **인프라 생성 → 앱 배포**가 자동화된다.
    
- Push 한 번으로 전체 DevOps 파이프라인이 실행되는 경험을 할 수 있다.
    

---

### 연습 문제

1. `on: pull_request` 이벤트를 추가해, PR 생성 시 Terraform Plan만 실행되도록 수정하라.
    
2. `schedule` 이벤트를 활용해 매일 새벽 3시에 Ansible Playbook을 실행해 로그를 업데이트해보라.
    
3. Terraform과 Ansible Job에 각각 `timeout-minutes: 15`를 추가해 장시간 실행되는 작업을 제한해보라.
    

---

# 9. GitHub Actions 기초

## 9.2 Hello World CI 실습

### 왜 Hello World부터 시작하는가

CI/CD 파이프라인은 처음 접하면 복잡해 보이지만, 사실 핵심은 단순하다.

- **이벤트(Event)**가 발생하면,
    
- **Job**이 실행되고,
    
- **Step**에서 명령이 차례대로 수행된다.
    

이 구조를 몸으로 익히는 가장 좋은 방법이 바로 “Hello World” 워크플로우다. 작은 성공 경험을 통해 GitHub Actions의 동작 원리를 명확히 이해할 수 있다.

---

### 아키텍처 개념

```
[GitHub Repository]
   └── .github/workflows/hello.yml
        ↓ (Event: push)
   └── Job: build
        └── Step 1: checkout
        └── Step 2: echo "Hello, World!"
```

- main 브랜치에 코드가 Push되면 `hello.yml` Workflow가 실행된다.
    
- `build` Job이 실행되며, Step에서 단순히 문자열을 출력한다.
    

---

### 코드 예시

#### `.github/workflows/hello.yml`

```yaml
name: Hello World CI

on:
  push:
    branches:
      - main

jobs:
  build:
    runs-on: ubuntu-latest

    steps:
      - name: Checkout code
        uses: actions/checkout@v3

      - name: Run Hello World
        run: echo "Hello, World! CI pipeline is working 🚀"
```

---

### 코드 해설

1. **on: push**
    
    - main 브랜치에 코드가 Push될 때 실행.
        
2. **jobs: build**
    
    - `ubuntu-latest` VM(런너)에서 실행되는 Job.
        
3. **steps**
    
    - `actions/checkout@v3`: 저장소 코드를 가져온다.
        
    - `echo "Hello, World!"`: 가장 단순한 실행 명령.
        

---

### 실습 절차

1. `.github/workflows` 디렉토리 생성
    
    ```bash
    mkdir -p .github/workflows
    nano .github/workflows/hello.yml
    ```
    
2. YAML 코드 작성 후 저장.
    
3. GitHub에 Push
    
    ```bash
    git add .
    git commit -m "Add Hello World CI workflow"
    git push origin main
    ```
    
4. GitHub 저장소 → **Actions 탭** → `Hello World CI` 실행 로그 확인.
    
    - `Run Hello World` 단계에서 “Hello, World! CI pipeline is working 🚀” 출력 확인.
        

---

### 문제 해결

- **Workflow가 실행되지 않음**  
    → main 브랜치가 아닌 다른 브랜치에 Push했는지 확인.  
    → YAML 들여쓰기 오류(`2 space` 권장) 여부 점검.
    
- **Invalid workflow file**  
    → GitHub Actions는 YAML 구문에 매우 엄격. `:` 뒤 공백, `-` 위치를 꼼꼼히 확인.
    

---

### 학습 정리

- GitHub Actions의 첫걸음은 “Hello World”다.
    
- Event → Job → Step 구조가 실제로 어떻게 실행되는지 체험한다.
    
- 작은 성공 경험을 통해 이후 Terraform, Ansible 자동화로 자연스럽게 확장할 수 있다.
    

---

### 연습 문제

1. Hello World 출력 대신 `date` 명령을 실행해 빌드 시간 로그를 출력해보라.
    
2. Push 이벤트 외에 `pull_request` 이벤트를 추가해, PR 생성 시에도 Hello World가 실행되게 수정해보라.
    
3. `name: Run Hello World` Step을 두 개 만들어, 하나는 “Hello Dev!”, 다른 하나는 “Hello Prod!”를 출력하도록 해보라.
    
