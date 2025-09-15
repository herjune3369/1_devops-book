
# 13. Terraform State 관리

## 13.1 GitHub Actions 충돌 문제와 원인

### Terraform State란 무엇인가

Terraform은 선언형 도구다.

- `main.tf`에 “EC2 하나, RDS 하나”라고 작성하면, 실제 클라우드 상태를 확인하고 **차이를 계산**하여 인프라를 만들거나 수정한다.
    
- 이때 Terraform은 단순히 코드만 보는 것이 아니라, **현재 배포된 인프라의 상태를 저장**한다.
    
- 이 저장 파일이 바로 **terraform.tfstate**이다.
    

즉, `terraform.tfstate`는 **클라우드 리소스와 코드의 싱크를 맞추는 기준점**이다.

- 로컬에서 실행하면 `terraform.tfstate`가 로컬 디렉토리에 저장된다.
    
- GitHub Actions에서 실행하면 Runner 환경에 임시로 생성된다.
    

---

### 충돌 문제가 발생하는 이유

1. **동시 실행**
    
    - 예: main 브랜치에 두 번 연속 push → 두 개의 GitHub Actions Workflow가 동시에 실행
        
    - 두 Workflow가 동시에 `terraform apply`를 실행하면서 같은 리소스를 수정하려 함 → 충돌 발생
        
2. **State 불일치**
    
    - A 개발자가 로컬에서 apply
        
    - B 개발자가 GitHub Actions로 apply
        
    - 두 환경의 `terraform.tfstate`가 달라져서, 서로 덮어쓰면서 의도치 않은 리소스 변경 발생
        
3. **단일 파일 저장소 문제**
    
    - 기본 설정에서는 state 파일이 단일 JSON 파일(`terraform.tfstate`)로 저장
        
    - 여러 사람이 동시에 수정하려고 하면 race condition(경쟁 상태)이 발생
        

---

### 실제 에러 사례

GitHub Actions 실행 로그에서 자주 보이는 에러:

```
Error: Error acquiring the state lock
Error message: ConditionalCheckFailedException: The conditional request failed
Lock Info:
  ID:        1234-5678-90
  Path:      terraform.tfstate
  Operation: OperationTypeApply
```

- **의미**: Terraform은 기본적으로 state 파일에 Lock을 걸어 동시 실행을 방지한다.
    
- **원인**: 원격 Lock 관리(S3+DynamoDB)를 쓰지 않고 로컬에 두었기 때문에, 여러 실행 환경이 서로 경쟁하게 된다.
    

---

### 해결책: 원격 State 관리

이 문제를 해결하려면 **Terraform State를 중앙에서 관리**해야 한다.  
대표적인 방법은 **AWS S3 + DynamoDB 조합**이다.

- **S3**: `terraform.tfstate` 파일을 저장하는 중앙 저장소 역할
    
- **DynamoDB**: Lock 정보를 기록해 충돌 방지
    

---

### 코드 예시

#### `backend.tf`

```hcl
terraform {
  backend "s3" {
    bucket         = "my-terraform-state-bucket"
    key            = "prod/terraform.tfstate"
    region         = "ap-northeast-2"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}
```

---

#### DynamoDB 테이블 생성 (예시 Terraform 코드)

```hcl
resource "aws_dynamodb_table" "terraform_locks" {
  name           = "terraform-locks"
  billing_mode   = "PAY_PER_REQUEST"
  hash_key       = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}
```

---

### GitHub Actions Workflow 수정

`.github/workflows/deploy.yml`

```yaml
- name: Terraform Init with Remote Backend
  run: terraform init -input=false
  working-directory: ./terraform
  env:
    AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
    AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
```

- 이제 `terraform init` 실행 시 S3 버킷과 DynamoDB를 사용하여 state를 중앙에서 관리한다.
    
- 동시에 여러 Job이 실행되더라도 DynamoDB Lock이 걸리므로 충돌을 방지할 수 있다.
    

---

### 학습 정리

- Terraform은 현재 클라우드 리소스를 추적하기 위해 state 파일(`terraform.tfstate`)을 사용한다.
    
- GitHub Actions 같은 CI/CD 환경에서는 state 파일이 로컬에만 저장되면 충돌이 발생한다.
    
- 이를 해결하기 위해 **원격 backend(S3 + DynamoDB)**를 사용하여 state와 Lock을 중앙에서 관리해야 한다.
    

---

### 연습 문제

1. `backend.tf`를 작성해 S3 + DynamoDB 기반의 원격 backend를 구성해보라.
    
2. GitHub Actions에서 `terraform apply`를 동시에 실행했을 때 DynamoDB Lock이 어떻게 동작하는지 실험해보라.
    
3. `prod` 외에 `dev` 환경을 추가해 state 파일을 분리(`dev/terraform.tfstate`)하는 방식을 적용해보라.
    

---

# 13. Terraform State 관리

## 13.2 원격 State (S3 + DynamoDB) 활용

### 왜 원격 State가 필요한가

Terraform은 `terraform.tfstate`라는 파일을 기준으로 클라우드 리소스의 현재 상태를 추적한다.

- 로컬에서만 state를 관리하면, **팀 협업**이나 **CI/CD 환경**에서 충돌이 쉽게 발생한다.
    
- GitHub Actions처럼 여러 실행 환경이 동시에 배포를 수행하면 state 불일치 문제가 생긴다.
    
- 이 문제를 해결하기 위해 state 파일을 중앙 저장소(S3)에 두고, 동시에 실행되는 작업은 DynamoDB Lock을 통해 관리한다.
    

즉, 원격 State는 **“하나의 진실(Source of Truth)”**을 제공한다.

---

### 아키텍처 개요

```
[Terraform]
   └── backend "s3"
         ├── S3 버킷: tfstate 파일 저장
         └── DynamoDB 테이블: Lock 관리
[GitHub Actions]
   └── terraform init → S3에서 state 동기화
   └── terraform apply → DynamoDB Lock 획득
[AWS Cloud]
   └── 실제 인프라 리소스
```

---

### 구현 단계

#### 1. S3 버킷 생성

Terraform state를 저장할 S3 버킷을 만든다.

```hcl
resource "aws_s3_bucket" "tf_state" {
  bucket = "my-terraform-state-bucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}
```

- **versioning**: state 파일의 변경 이력을 관리할 수 있음.
    
- **encryption**: AES256으로 암호화해 보안 강화.
    
- **prevent_destroy**: 실수로 버킷 삭제를 방지.
    

---

#### 2. DynamoDB 테이블 생성

Terraform Lock 관리를 위한 DynamoDB 테이블을 만든다.

```hcl
resource "aws_dynamodb_table" "tf_locks" {
  name         = "terraform-locks"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}
```

- `LockID`는 Terraform이 자동으로 생성해 기록하는 값이다.
    
- 이 테이블 덕분에 동시에 실행되는 `terraform apply`가 충돌하지 않는다.
    

---

#### 3. Terraform Backend 설정

`backend.tf` 파일을 만들어 backend를 정의한다.

```hcl
terraform {
  backend "s3" {
    bucket         = "my-terraform-state-bucket"
    key            = "prod/terraform.tfstate"
    region         = "ap-northeast-2"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}
```

- `bucket`: state 파일이 저장될 S3 버킷 이름
    
- `key`: state 파일의 경로 (환경별로 분리 가능 → dev, prod 등)
    
- `region`: AWS 리전
    
- `dynamodb_table`: Lock 관리를 위한 DynamoDB 테이블
    
- `encrypt`: S3 저장 시 암호화 활성화
    

---

### GitHub Actions에서 원격 State 사용

`.github/workflows/deploy.yml`

```yaml
jobs:
  terraform:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout repository
        uses: actions/checkout@v3

      - name: Set up Terraform
        uses: hashicorp/setup-terraform@v2

      - name: Terraform Init with Remote Backend
        run: terraform init -input=false
        working-directory: ./terraform
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}

      - name: Terraform Apply
        run: terraform apply -auto-approve
        working-directory: ./terraform
        env:
          AWS_ACCESS_KEY_ID: ${{ secrets.AWS_ACCESS_KEY_ID }}
          AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
```

- `terraform init` 실행 시 S3와 DynamoDB를 자동으로 연결한다.
    
- 동시에 두 명이 배포를 시도하면 DynamoDB Lock이 걸려서 순차적으로 실행된다.
    

---

### 실습 절차

1. S3 버킷과 DynamoDB 테이블을 Terraform 코드로 생성한다.
    
2. `backend.tf`를 추가해 Terraform이 원격 backend를 사용하도록 설정한다.
    
3. `terraform init`을 실행하면 로컬 state가 S3로 이전된다.
    
4. GitHub Actions에서 동일한 backend를 사용해 state를 공유한다.
    
5. 여러 사람이 동시에 실행해도 Lock이 적용되는지 확인한다.
    

---

### 문제 해결

- **Error acquiring the state lock**  
    → DynamoDB 테이블이 없거나 IAM 권한 부족.
    
- **State file not found in S3**  
    → `terraform init -reconfigure` 실행하여 backend 설정을 새로 반영.
    
- **권한 오류 (AccessDenied)**  
    → GitHub Secrets에 등록된 AWS Key 권한 확인 (S3/DynamoDB FullAccess 필요).
    

---

### 학습 정리

- 원격 State는 협업 환경에서 **단일 진실(Source of Truth)**을 제공한다.
    
- S3는 state 저장소, DynamoDB는 Lock 관리 역할을 한다.
    
- GitHub Actions와 함께 사용하면, 충돌 없는 안정적인 CI/CD 배포가 가능하다.
    
- 환경별로 `key`를 분리하면(dev/prod) 멀티 환경 관리도 쉽게 할 수 있다.
    

---

### 연습 문제

1. S3 버킷을 `dev/terraform.tfstate`와 `prod/terraform.tfstate`로 분리해, 환경별 state 파일을 구성해보라.
    
2. Terraform을 동시에 두 번 실행해보고, DynamoDB Lock이 걸리는 상황을 직접 관찰해보라.
    
3. state 파일에 민감한 정보(예: DB 비밀번호)가 없는지 확인하고, 필요한 경우 `sensitive = true` 옵션을 활용해보라.
    



