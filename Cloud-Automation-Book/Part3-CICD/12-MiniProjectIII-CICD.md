
# 12. Mini Project III – CI/CD 파이프라인 완성

## 12.1 코드 수정 → 자동 배포

### 왜 CI/CD 파이프라인이 중요한가

운영 환경에서는 개발자가 매번 서버에 직접 들어가 코드를 수정하는 방식은 불가능하다.

- 코드 수정 후 테스트와 배포가 지연되면 **비즈니스 민첩성**이 떨어진다.
    
- 수동 배포는 실수 가능성이 높아 **장애**를 초래한다.
    
- 여러 개발자가 협업할 경우 배포 버전 충돌이 발생한다.
    

CI/CD 파이프라인은 이런 문제를 해결한다.

- **코드 수정 → GitHub Push → 자동 배포**
    
- 테스트, 빌드, 배포가 모두 자동으로 이어진다.
    
- 운영자는 GitHub Actions 로그만 확인하면 된다.
    

---

### 아키텍처 개요

```
개발자
   └── GitHub (main 브랜치 Push)
        ↓ (Event: push)
[GitHub Actions Workflow]
   ├── Job 1: Terraform (인프라 확인/갱신)
   ├── Job 2: Ansible (앱 재배포)
        ↓
[AWS Cloud]
   └── EC2 (Flask 앱 자동 업데이트)
   └── RDS (DB 유지)
   └── ALB (사용자 요청 처리)
```

- 개발자가 코드를 수정해 Push하면 GitHub Actions가 자동 실행된다.
    
- Terraform은 인프라가 최신 상태인지 확인하고, Ansible은 앱을 새 버전으로 배포한다.
    
- 최종 사용자는 ALB를 통해 자동 업데이트된 앱을 바로 사용한다.
    

---

### 코드 예시

#### `.github/workflows/deploy.yml` (CI/CD 완성본)

```yaml
name: Full CI/CD Pipeline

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

### Flask 앱 코드 수정 예시

`templates/app.py.j2`

```python
@app.route("/")
def index():
    return "🚀 Deployed with CI/CD! This is the new version."
```

---

### 실행 절차

1. Flask 앱 코드 수정 (`templates/app.py.j2`).
    
2. GitHub 저장소에 Push.
    
    ```bash
    git add .
    git commit -m "Update Flask app message"
    git push origin main
    ```
    
3. GitHub Actions 자동 실행.
    
    - Terraform → Ansible 순서로 실행됨.
        
    - 변경된 `app.py`가 EC2에 자동 배포됨.
        
4. ALB DNS로 접속.
    
    - “🚀 Deployed with CI/CD! This is the new version.” 메시지가 표시되면 성공.
        

---

### 문제 해결

- **코드가 배포되지 않음**  
    → Ansible Playbook에 `notify: Restart Flask`가 포함되어 있는지 확인.
    
- **Terraform 단계가 오래 걸림**  
    → 변경 사항이 없더라도 `apply` 실행됨 → `terraform plan` 조건부 실행으로 개선 가능.
    
- **Ansible에서 DB 비밀번호 누락**  
    → Secrets 설정 확인. `DB_PASSWORD`가 등록되지 않았다면 배포 실패.
    

---

### 학습 정리

- CI/CD 파이프라인은 **코드 수정 → 자동 배포** 흐름을 보장한다.
    
- Terraform은 인프라를 최신 상태로 유지하고, Ansible은 앱을 재배포한다.
    
- Secrets과 Output 전달을 통해 보안성과 자동화가 모두 확보된다.
    
- 이제 사람이 개입하지 않고도 **완전 자동화된 DevOps 배포**를 경험할 수 있다.
    

---

### 연습 문제

1. main 브랜치 대신 `develop` 브랜치에 Push할 때는 `terraform plan`만 실행되도록 Workflow를 수정해보라.
    
2. Ansible Playbook에 `version: "{{ lookup('env','GITHUB_SHA') }}"` 변수를 추가해, 앱이 현재 GitHub Commit SHA를 반환하게 수정하라.
    
3. Workflow 실행 완료 후 `curl` 명령으로 ALB DNS에 자동 접속해 응답 메시지를 출력하는 Step을 추가해보라.
    
---

# 12. Mini Project III – CI/CD 파이프라인 완성

## 12.2 ALB 접속 검증 자동화

### 왜 ALB 검증이 필요한가

- 배포가 완료되더라도 Flask 앱이 정상적으로 실행되지 않을 수 있다.
    
- ALB(Target Group)의 헬스 체크가 실패하면 사용자 요청이 차단된다.
    
- CI/CD 파이프라인은 “배포 성공”이 아니라 “서비스 정상 동작”까지 보장해야 한다.
    

따라서 GitHub Actions Workflow 마지막 단계에 **ALB DNS로 접속 테스트**를 추가해,

- 앱이 응답을 반환하는지,
    
- DB와 연결이 정상적인지,
    
- HTTP 상태 코드가 200인지,  
    자동으로 검증해야 한다.
    

---

### 아키텍처 개요

```
코드 Push (main 브랜치)
   ↓
[GitHub Actions Workflow]
   ├── Job 1: Terraform (인프라 갱신)
   ├── Job 2: Ansible (앱 배포)
   └── Job 3: Verify (ALB 접속 검증)
        ↓
[ALB]
   └── Target Group (EC2 Flask 인스턴스)
        └── Flask + RDS 연결
```

---

### 코드 예시

#### `.github/workflows/deploy.yml` (ALB 검증 Step 추가)

```yaml
name: Full CI/CD with Verification

on:
  push:
    branches:
      - main

jobs:
  terraform:
    runs-on: ubuntu-latest
    outputs:
      alb_dns: ${{ steps.get_output.outputs.alb_dns }}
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
          echo "alb_dns=$(terraform output -raw alb_dns_name)" >> $GITHUB_OUTPUT
        working-directory: ./terraform

  ansible:
    runs-on: ubuntu-latest
    needs: terraform
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Install Ansible
        run: sudo apt update && sudo apt install -y ansible

      - name: Run Ansible Playbook
        run: |
          ansible-playbook -i inventory.ini ansible/flask-db-playbook.yml \
            -e "db_password=${{ secrets.DB_PASSWORD }}"

  verify:
    runs-on: ubuntu-latest
    needs: ansible
    steps:
      - name: Verify ALB is responding
        run: |
          for i in {1..10}; do
            STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://${{ needs.terraform.outputs.alb_dns }}/)
            if [ "$STATUS" -eq 200 ]; then
              echo "✅ ALB is healthy and responding with 200 OK"
              exit 0
            fi
            echo "⏳ Waiting for ALB... (attempt $i)"
            sleep 10
          done
          echo "❌ ALB did not respond with 200 OK"
          exit 1
```

---

### 코드 해설

1. **Terraform Job**
    
    - ALB DNS를 `outputs.tf`에서 추출(`alb_dns_name`).
        
    - `terraform output -raw alb_dns_name`으로 가져와 GitHub Actions Output으로 전달.
        
2. **Ansible Job**
    
    - Flask 앱 배포 수행.
        
    - DB 비밀번호는 Secrets에서 전달.
        
3. **Verify Job**
    
    - Ansible Job이 끝난 뒤 실행(`needs: ansible`).
        
    - `curl` 명령으로 ALB DNS에 접속해 HTTP 상태 코드 확인.
        
    - 최대 10번(100초)까지 대기하며, 정상 응답이 없으면 실패 처리.
        

---

### 실습 절차

1. `outputs.tf`에 ALB DNS 출력 추가
    

```hcl
output "alb_dns_name" {
  value = aws_lb.app_alb.dns_name
}
```

2. GitHub Actions Workflow에 `verify` Job 추가.
    
3. Flask 앱 코드 수정 후 main 브랜치에 Push.
    
4. Actions 실행 → Terraform → Ansible → Verify 순으로 진행.
    
5. Verify 단계에서 “✅ ALB is healthy and responding with 200 OK” 로그 확인.
    

---

### 문제 해결

- **curl: command not found**  
    → GitHub Runner는 curl 기본 설치됨. 만약 로컬 실행이라면 설치 필요.
    
- **ALB 응답 없음**  
    → Target Group 헬스 체크 실패 → Flask 실행 상태 및 보안 그룹(5000 포트) 확인.
    
- **응답은 오지만 상태 코드 302/403**  
    → Flask 라우트 설정 또는 보안 정책 문제. `/` 대신 `/health` 엔드포인트를 헬스 체크 경로로 지정하는 것도 방법.
    

---

### 학습 정리

- CI/CD 파이프라인은 배포 성공이 아니라 **서비스 정상 응답까지 보장**해야 한다.
    
- Terraform Output으로 ALB DNS를 자동 추출해 검증 단계에 활용할 수 있다.
    
- `curl`을 이용한 간단한 헬스 체크는 가장 보편적인 검증 방식이다.
    
- 실패 시 워크플로우가 중단되므로, 잘못된 배포가 운영에 반영되지 않게 할 수 있다.
    

---

### 연습 문제

1. Verify Job에서 `/list` 엔드포인트를 호출해 DB 연결까지 검증하도록 수정해보라.
    
2. GitHub Actions 로그에 ALB DNS와 응답 메시지를 출력하도록 개선하라.
    
3. `workflow_dispatch` 이벤트를 추가해, 수동 실행 시에도 검증 단계만 실행되도록 해보라.
    


---

# 12. Mini Project III – CI/CD 파이프라인 완성

## 12.3 최종 보고서 및 포트폴리오화

### 왜 보고서와 포트폴리오가 필요한가

- DevOps는 결과물만큼이나 **과정(Process)과 설계 의도(Design Rationale)**가 중요하다.
    
- 기업 채용 면접이나 산학 프로젝트에서는 “자동화 환경을 구축했다”는 말보다, **구체적 아키텍처와 단계별 증거**를 보여주는 것이 훨씬 설득력이 있다.
    
- 따라서 이번 절에서는 지금까지 만든 CI/CD 과정을 **최종 보고서**와 **포트폴리오** 형태로 정리한다.
    

---

### 최종 보고서 구성 예시

1. **프로젝트 개요**
    
    - 주제: Terraform + Ansible + GitHub Actions 기반 DevOps 자동화
        
    - 목표: 코드 수정 → 자동 배포 → ALB 접속 검증까지의 CI/CD 파이프라인 완성
        
2. **아키텍처 다이어그램**
    

```
개발자 → GitHub Push
        ↓
GitHub Actions Workflow
 ├── Terraform Job (인프라 배포)
 ├── Ansible Job (앱 배포)
 └── Verify Job (ALB 헬스 체크)
        ↓
AWS Cloud
 ├── VPC / Subnet
 ├── EC2 (Flask App)
 ├── RDS (MySQL)
 └── ALB (로드밸런싱)
```

3. **구현 단계**
    
    - 1단계: Terraform으로 EC2, RDS, ALB 자동화
        
    - 2단계: Ansible로 Flask 앱 + DB 연결 배포
        
    - 3단계: GitHub Actions로 CI/CD 연동
        
    - 4단계: Terraform Output → Ansible 변수 전달
        
    - 5단계: ALB 접속 검증 자동화
        
4. **주요 코드 스니펫**
    
    - `.github/workflows/deploy.yml`
        
    - `ansible/flask-db-playbook.yml`
        
    - `templates/app.py.j2`
        
    - `terraform/outputs.tf`
        
5. **검증 결과**
    
    - Push → 자동 배포 로그 캡처
        
    - ALB DNS 접속 화면 캡처
        
    - DB 데이터 추가/조회 성공 로그
        
6. **문제 해결 경험**
    
    - Terraform State 충돌 → S3 + DynamoDB 백엔드로 개선
        
    - Ansible SSH Permission 오류 → Key 권한 수정 (`chmod 400`)
        
    - RDS 연결 오류 → 보안 그룹 규칙 점검 및 수정
        
7. **확장 아이디어**
    
    - HTTPS(443) + ACM 인증서 적용
        
    - GitHub Actions에서 보안 스캔 도구(Trivy, Checkov) 연계
        
    - Kubernetes(EKS)로 확장
        

---

### 포트폴리오 구성 예시

- **GitHub Repository 구조**
    

```
my-devops-project/
 ├── terraform/              # 인프라 코드
 ├── ansible/                # 배포 코드
 ├── templates/              # Flask 앱 템플릿
 ├── .github/workflows/      # CI/CD Workflow
 ├── docs/                   # 보고서 및 다이어그램
 └── README.md               # 프로젝트 소개
```

- **README.md 주요 항목**
    
    - 프로젝트 개요
        
    - 아키텍처 다이어그램
        
    - 실행 방법
        
    - 배포 결과 스크린샷
        
    - 학습 포인트 & 확장 아이디어
        

---

### 보고서 예시 코드 블록

#### `README.md`

```markdown
# DevOps CI/CD 프로젝트

## 📌 프로젝트 개요
Terraform + Ansible + GitHub Actions를 활용하여
코드 수정 → 자동 배포 → ALB 검증까지 자동화하는
CI/CD 파이프라인을 구축하였다.

## 📌 아키텍처
![architecture](docs/architecture.png)

## 📌 실행 방법
1. GitHub Secrets 등록 (AWS, DB Password)
2. main 브랜치에 코드 Push
3. GitHub Actions Workflow 자동 실행
4. ALB DNS 접속 → 서비스 확인

## 📌 배포 결과
- Actions 실행 로그 캡처
- ALB 접속 성공 화면
```

---

### 학습 정리

- 최종 보고서는 단순 코드보다 **설계와 검증 과정**을 담는 것이 핵심이다.
    
- 포트폴리오는 GitHub 저장소 구조와 README 중심으로 구성하되, **누구나 따라 할 수 있는 실행 방법**을 포함해야 한다.
    
- DevOps 프로젝트는 기술적 완성도와 함께 **문서화 역량**이 중요하다.
    

---

### 연습 문제

1. 이번 장에서 만든 내용을 기반으로, Markdown 형식의 “최종 프로젝트 보고서”를 작성해보라.
    
2. 아키텍처 다이어그램을 draw.io 또는 Mermaid로 추가해 README에 포함시켜보라.
    
3. GitHub Pages를 활성화해, 프로젝트 문서를 웹사이트 형태로 공개해보라.
    

---

# 12. Mini Project III – CI/CD 파이프라인 완성

## 12.3 최종 보고서 및 포트폴리오화

### CI/CD 프로젝트의 완결

앞에서 우리는 Terraform으로 인프라를 자동화하고, Ansible로 애플리케이션을 배포했으며, GitHub Actions를 통해 두 과정을 하나의 파이프라인으로 연결했다.  
마지막으로 ALB 접속 검증까지 자동화함으로써, **코드 수정 → 자동 배포 → 서비스 검증**이라는 DevOps의 정수를 구현했다.

하지만 여기서 끝내서는 안 된다. 학습이나 실무 경험은 반드시 **문서화**와 **포트폴리오화**를 통해 남겨야 가치가 극대화된다.  
즉, 이번 절에서는 우리가 구축한 전체 과정을 **보고서**와 **GitHub 포트폴리오**라는 두 가지 형태로 정리한다.

---

### 최종 보고서 구성

보고서는 프로젝트 수행 과정을 단계별로 설명하는 문서이다.  
아래는 일반적인 보고서 목차 예시다.

1. **프로젝트 개요**
    
    - 주제: 클라우드 인프라 및 CI/CD 자동화
        
    - 목표: 코드 변경 시 자동으로 배포되고 서비스가 정상 동작하는 파이프라인 완성
        
2. **아키텍처 다이어그램**
    

```mermaid
flowchart TD
    A[개발자 코드 Push] --> B[GitHub Actions]
    B --> C[Terraform Job: 인프라 생성/갱신]
    B --> D[Ansible Job: 앱 배포]
    B --> E[Verify Job: ALB 접속 검증]
    C --> F[AWS Cloud: VPC, EC2, RDS, ALB]
    D --> F
    E --> F
```

3. **구현 단계**
    
    - Terraform → Ansible → GitHub Actions → Output 전달 → Verify 검증
        
4. **주요 코드 스니펫**
    
    - `.github/workflows/deploy.yml`
        
    - `ansible/flask-db-playbook.yml`
        
    - `terraform/outputs.tf`
        
    - `templates/app.py.j2`
        
5. **배포 결과**
    
    - GitHub Actions 실행 로그 캡처
        
    - ALB DNS 접속 성공 화면
        
    - DB 연결 확인 결과
        
6. **문제 해결 사례**
    
    - Terraform state 충돌 → 원격 backend(S3+DynamoDB)로 개선
        
    - SSH Permission 오류 → Key 파일 권한 수정
        
    - Flask 앱 실행 충돌 → systemd 서비스로 전환
        
7. **향후 확장 아이디어**
    
    - HTTPS 적용 (ACM 인증서)
        
    - GitHub Actions에 보안 스캔(Trivy, Checkov) 연계
        
    - Kubernetes(EKS) 기반 확장
        

---

### GitHub 포트폴리오 구성

포트폴리오는 공개 저장소를 기반으로 한다.  
누구나 클론하고 실행할 수 있도록 명확히 구조화하는 것이 핵심이다.

```
my-devops-project/
 ├── terraform/              # 인프라 코드
 │    ├── main.tf
 │    ├── variables.tf
 │    └── outputs.tf
 ├── ansible/                # 배포 코드
 │    ├── flask-db-playbook.yml
 │    └── roles/
 ├── templates/              # Flask 앱 템플릿
 │    └── app.py.j2
 ├── .github/workflows/      # CI/CD Workflow
 │    └── deploy.yml
 ├── docs/                   # 다이어그램 및 보고서
 │    └── architecture.png
 └── README.md               # 프로젝트 개요 및 실행 방법
```

---

### README.md 작성 예시

```markdown
# 🚀 DevOps CI/CD 프로젝트

## 📌 개요
Terraform, Ansible, GitHub Actions를 활용해
**코드 수정 → 자동 배포 → ALB 검증**까지 완전 자동화된
CI/CD 파이프라인을 구축했습니다.

## 📌 아키텍처
![architecture](docs/architecture.png)

## 📌 실행 방법
1. GitHub Secrets에 AWS Key와 DB Password 등록
2. main 브랜치에 코드 Push
3. GitHub Actions 자동 실행
4. ALB DNS 접속 → 배포 결과 확인

## 📌 배포 결과
- GitHub Actions 로그 확인
- ALB DNS 접속 성공
- DB 연결 정상 작동
```

---

### 코드 자동 보고서화

최종 보고서를 자동으로 생성하는 방법도 추가할 수 있다.  
예를 들어, Python 스크립트를 작성해 Actions 실행 로그와 ALB 응답 결과를 Markdown으로 정리하면, **실시간 보고서**를 얻을 수 있다.

#### 예시 스크립트 (`scripts/generate_report.py`)

```python
import requests
import datetime

alb_dns = "http://my-alb-123456.ap-northeast-2.elb.amazonaws.com"
response = requests.get(alb_dns)

with open("docs/report.md", "w") as f:
    f.write("# 🚀 배포 보고서\n\n")
    f.write(f"**날짜:** {datetime.datetime.now()}\n\n")
    f.write(f"**ALB 주소:** {alb_dns}\n\n")
    f.write(f"**응답 코드:** {response.status_code}\n\n")
    f.write(f"**응답 내용:** {response.text}\n")
```

GitHub Actions에 이 스크립트를 추가하면, 배포가 끝날 때마다 자동 보고서가 `docs/report.md`로 업데이트된다.

---

### 학습 정리

- 최종 보고서는 프로젝트 과정과 결과를 한눈에 보여준다.
    
- GitHub 포트폴리오는 실행 가능한 코드와 README 중심으로 구성해야 한다.
    
- 자동 보고서 스크립트를 추가하면 최신 상태의 결과를 항상 유지할 수 있다.
    
- DevOps 프로젝트는 코드 + 문서 + 자동화의 삼박자가 맞아야 완성된다.
    

---

### 연습 문제

1. 이번 프로젝트의 보고서를 Markdown(`report.md`)으로 직접 작성해보고, GitHub Pages로 웹에 게시해보라.
    
2. `generate_report.py`를 확장하여 DB 연결 결과까지 포함시키도록 수정하라.
    
3. README에 “문제 해결 경험” 항목을 추가해, 본인이 해결한 구체적인 사례를 기술하라.
    

