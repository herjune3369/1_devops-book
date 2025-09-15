
# 1. Terraform 기본 개념과 실습

## 1.1 IaC(Infrastructure as Code) 개요

### 왜 IaC가 필요한가

클라우드 이전 시대에는 서버를 구축하려면 관리자들이 직접 데이터센터에 가서 케이블을 연결하고, 서버를 랙에 장착한 뒤 운영체제를 설치했다. 방화벽 규칙을 변경하거나 네트워크 구성을 바꾸는 일도 모두 사람이 손으로 작업했다.

그러나 클라우드 환경에서는 수백, 수천 대의 서버와 네트워크 자원이 **버튼 몇 번**으로 만들어졌다가 사라진다. 이런 환경에서 수동으로 클릭하며 인프라를 관리하는 것은 불가능하다. **자동화**가 반드시 필요하다.

여기서 등장하는 개념이 바로 **IaC(Infrastructure as Code, 인프라를 코드로 관리하는 방식)**이다.

- 서버, 네트워크, 데이터베이스 같은 인프라 자원을 **코드**로 정의하고,
    
- 코드 변경 이력을 Git 같은 버전 관리 시스템으로 추적하며,
    
- 누구나 동일한 환경을 재현할 수 있게 만든다.
    

즉, IaC는 인프라를 소프트웨어처럼 다루는 방법론이다.

---

### IaC의 장점

1. **재현 가능성 (Reproducibility)**
    
    - 같은 코드를 실행하면 동일한 환경을 어디서든 만들 수 있다.
        
    - “내 로컬에서는 되는데 서버에서는 안 돼요” 문제가 줄어든다.
        
2. **버전 관리 (Version Control)**
    
    - 인프라 변경 내역을 Git으로 관리할 수 있다.
        
    - “어제는 잘 됐는데 오늘은 왜 안 되지?” 할 때, 과거 코드로 되돌릴 수 있다.
        
3. **자동화 (Automation)**
    
    - 클릭 대신 명령어 한 줄로 수십 개 서버를 동시에 생성할 수 있다.
        
    - CI/CD 파이프라인과 연결하면 코드 푸시만으로 자동 배포된다.
        
4. **협업 (Collaboration)**
    
    - 인프라 구성을 문서가 아닌 코드로 공유하므로, 누구나 같은 이해를 갖는다.
        
    - DevOps, 보안, 운영팀이 같은 코드 베이스에서 협력할 수 있다.
        

---

### 아키텍처 개요

이번 책에서 다룰 IaC의 첫 번째 대상은 **Terraform**이다.

Terraform은 HashiCorp에서 만든 오픈소스 IaC 도구로, 다음과 같은 특징을 가진다.

- 멀티 클라우드 지원: AWS, Azure, GCP를 비롯해 수백 개의 Provider를 지원한다.
    
- 선언형 언어(HCL, HashiCorp Configuration Language) 사용: “무엇을 만들지”만 정의하면 Terraform이 “어떻게 만들지”를 알아서 처리한다.
    
- `plan → apply → destroy` 워크플로우: 변경 사항을 미리 확인하고, 적용하고, 필요 시 삭제까지 관리한다.
    

---

### Terraform 코드 예시

아래 예제는 **EC2 한 대**를 띄우는 가장 단순한 IaC 코드다.

```hcl
provider "aws" {
  region = "ap-northeast-2"
}

resource "aws_instance" "example" {
  ami           = "ami-0c9c942bd7bf113a2" # Ubuntu 20.04 LTS
  instance_type = "t2.micro"

  tags = {
    Name = "hello-terraform"
  }
}
```

- `provider`: 어떤 클라우드를 사용할지 지정 (여기서는 AWS 서울 리전).
    
- `resource`: 만들 자원. `aws_instance`는 EC2 인스턴스를 뜻한다.
    
- `tags`: AWS 콘솔에서 쉽게 구분하기 위해 이름을 붙인다.
    

---

### 실습 절차

1. Terraform 설치 확인
    
    ```bash
    terraform -version
    ```
    
    설치되어 있지 않다면 [terraform.io](https://www.terraform.io/)에서 다운로드한다.
    
2. 프로젝트 디렉토리 생성
    
    ```bash
    mkdir terraform-intro && cd terraform-intro
    nano main.tf
    ```
    
    위 예제 코드를 `main.tf`에 입력한다.
    
3. Terraform 실행
    
    ```bash
    terraform init
    terraform plan
    terraform apply
    ```
    
    - `init`: Provider 플러그인 다운로드
        
    - `plan`: 생성될 리소스 미리보기
        
    - `apply`: 실제로 리소스 생성
        
4. AWS 콘솔에서 EC2 인스턴스 생성 여부 확인
    
5. 정리하기
    
    ```bash
    terraform destroy
    ```
    
    생성된 리소스를 삭제한다.
    

---

### 문제 해결

- **권한 오류 (Access Denied)**  
    → AWS CLI에 올바른 IAM 자격 증명이 설정되어 있는지 확인 (`aws configure`).
    
- **Terraform init 실패**  
    → 인터넷 연결 여부, AWS Provider 버전 문제 확인.
    
- **apply 했는데 EC2가 안 보인다**  
    → 리전을 잘못 지정했을 가능성이 크다. (예: `us-east-1` 대신 `ap-northeast-2`).
    

---

### 학습 정리

- IaC는 인프라를 코드로 관리하는 방법론으로, 자동화·재현성·협업에 큰 장점을 제공한다.
    
- Terraform은 멀티 클라우드를 지원하는 대표적인 IaC 도구다.
    
- `provider`와 `resource` 개념을 이해하는 것이 시작의 핵심이다.
    
- `init → plan → apply → destroy` 흐름이 Terraform의 기본 워크플로우다.
    

---

### 연습 문제

1. 위 예제를 실행하여 실제로 EC2 한 대를 만들어본 뒤, AWS 콘솔에서 확인하라.
    
2. `instance_type`을 `t3.micro`로 바꾸고 `terraform apply`를 다시 실행했을 때 어떤 변화가 생기는지 확인하라.
    
3. `terraform destroy`를 실행하여 리소스를 정리한 후, 다시 `apply` 했을 때 인스턴스 ID가 달라지는지 비교해보라.
    

---

좋습니다 교수님 🙆 이번에는 **1.2 Provider, Resource, Variable**을 책처럼 풀어드리겠습니다. IaC 개요(1.1)에서 기본 개념을 다졌으니, 이제는 Terraform의 핵심 구성 요소들을 이해하고 코드로 다뤄보는 단계입니다. 구성은 **배경 → 필요성 → 아키텍처 개념 → 코드 예시 → 실습 절차 → 문제 해결 → 학습 정리 → 연습 문제**입니다.

---

# 1. Terraform 기본 개념과 실습

## 1.2 Provider, Resource, Variable

### 왜 이 세 가지가 중요한가

Terraform은 인프라를 코드로 정의하는 도구다. 하지만 코드의 기본 단위를 어떻게 구성하는지를 이해하지 못하면, 실제 자동화를 진행할 때 금방 막히게 된다.

Terraform의 세계를 이해하려면 반드시 세 가지 기본 요소를 알아야 한다.

1. **Provider** – “어떤 클라우드/플랫폼을 다룰 것인가?”
    
2. **Resource** – “무엇을 만들 것인가?”
    
3. **Variable** – “어떻게 유연하게 관리할 것인가?”
    

이 세 가지는 마치 프로그래밍 언어에서 **라이브러리, 객체, 변수**와 같다. Terraform의 모든 코드는 이들을 조합해 만들어진다.

---

### 개념 정리

1. **Provider**
    
    - AWS, GCP, Azure 같은 클라우드 서비스와 Terraform을 연결해주는 플러그인.
        
    - `provider "aws"`를 선언하면 Terraform은 AWS API를 호출해 리소스를 생성한다.
        
2. **Resource**
    
    - 실제로 생성되는 인프라 자원.
        
    - 예: `aws_instance`(EC2), `aws_vpc`(가상 네트워크), `aws_db_instance`(RDS) 등.
        
3. **Variable**
    
    - 코드 안에서 반복되는 값, 환경에 따라 달라질 수 있는 값을 변수로 추출.
        
    - 예: 리전을 `ap-northeast-2`로 지정할지, `us-east-1`로 지정할지 환경마다 다르게 관리 가능.
        

---

### 코드 예시

아래 코드는 AWS에 EC2 인스턴스를 생성하면서, 변수를 활용해 리전(region)과 인스턴스 타입(instance_type)을 쉽게 바꿀 수 있도록 한 예시다.

```hcl
# 1. Provider 선언
provider "aws" {
  region = var.aws_region
}

# 2. Resource 선언 (EC2 인스턴스)
resource "aws_instance" "example" {
  ami           = "ami-0c9c942bd7bf113a2" # Ubuntu 20.04 LTS
  instance_type = var.instance_type

  tags = {
    Name = "terraform-example"
  }
}

# 3. Variable 정의
variable "aws_region" {
  description = "AWS 리전"
  default     = "ap-northeast-2"
}

variable "instance_type" {
  description = "EC2 인스턴스 타입"
  default     = "t2.micro"
}
```

---

### 코드 해설

- `provider "aws"`: AWS를 대상으로 작업하겠다는 선언. `region = var.aws_region`으로 리전을 변수화.
    
- `resource "aws_instance" "example"`: 실제로 EC2 한 대를 생성하는 자원 정의.
    
- `variable`: `aws_region`과 `instance_type`을 변수로 뽑아 재사용성과 가독성을 높임.
    

즉, 이 코드로 서울 리전(ap-northeast-2)에 `t2.micro` 타입 EC2를 생성한다. 만약 미국 동부 리전(us-east-1)에 `t3.micro`로 바꾸고 싶다면, 코드 수정 대신 변수만 바꿔주면 된다.

---

### 실습 절차

1. `main.tf` 파일 작성
    
    ```bash
    mkdir terraform-provider && cd terraform-provider
    nano main.tf
    ```
    
    위 코드 입력.
    
2. `terraform.tfvars` 파일 작성 (변수 값 지정)
    
    ```hcl
    aws_region    = "us-east-1"
    instance_type = "t3.micro"
    ```
    
    이렇게 작성하면 default 값 대신 이 파일에 있는 값이 적용된다.
    
3. Terraform 실행
    
    ```bash
    terraform init
    terraform plan
    terraform apply
    ```
    
    - `init`: AWS Provider 다운로드
        
    - `plan`: 실제 적용될 변경 사항 확인
        
    - `apply`: EC2 인스턴스 생성
        
4. AWS 콘솔에서 해당 리전(us-east-1)에 `t3.micro` 인스턴스가 생성되었는지 확인.
    

---

### 문제 해결

- **Error: No valid credential sources found**  
    → AWS CLI 자격 증명이 설정되지 않은 경우 (`aws configure`).
    
- **InvalidAMIID.NotFound**  
    → 특정 리전에는 지정한 AMI가 없을 수 있다. 해당 리전의 최신 Ubuntu AMI ID를 확인해야 한다.
    
- **변수 인식 안 됨**  
    → `terraform.tfvars` 파일이 같은 디렉토리에 있는지 확인.
    

---

### 학습 정리

- **Provider**는 Terraform과 클라우드 API를 연결하는 역할.
    
- **Resource**는 실제로 만들어지는 자원.
    
- **Variable**은 코드의 재사용성과 유연성을 높인다.
    
- IaC에서는 변수화를 통해 환경별 차이를 최소한의 코드 수정으로 반영할 수 있다.
    

---

### 연습 문제

1. `terraform.tfvars` 파일을 이용해 같은 코드로 **서울 리전(ap-northeast-2)**과 **도쿄 리전(ap-northeast-1)**에 각각 EC2를 생성해보라.
    
2. `instance_type` 변수를 `t2.micro`, `t3.micro`, `t3.small`로 바꿔가며 실행했을 때 인스턴스 크기가 어떻게 달라지는지 확인하라.
    
3. 변수를 정의할 때 `default`를 제거하고, 실행 시 `-var` 옵션으로 값을 전달해보라.
    
    ```bash
    terraform apply -var="aws_region=us-west-1" -var="instance_type=t2.small"
    ```
    


---

# 1. Terraform 기본 개념과 실습

## 1.3 EC2 배포 기초 실습

### 왜 EC2부터 시작하는가

클라우드 인프라의 출발점은 서버다. AWS에서 서버는 **EC2(Elastic Compute Cloud)**라는 이름으로 제공된다.  
EC2는 가상의 리눅스/윈도우 머신으로, 우리가 직접 운영체제를 관리하면서 애플리케이션을 실행할 수 있다.

처음 IaC를 실습할 때 EC2를 사용하는 이유는 명확하다.

- 가장 눈에 보이는 변화: 인스턴스가 콘솔에 바로 나타남.
    
- 다른 서비스의 기반: 웹 서버, DB 서버, 배치 작업 서버 등 모든 구조의 핵심.
    
- 접근성: 퍼블릭 IP를 통해 바로 접속 가능하므로 결과 확인이 쉽다.
    

따라서 IaC의 첫 번째 실습은 “Terraform으로 EC2 인스턴스 한 대를 만들고 접속해보기”다.

---

### 아키텍처 개요

```
[사용자 로컬 PC]
    ↓ (Terraform)
[AWS Cloud]
    ↓
[EC2 Instance: Ubuntu 20.04]
    └─ Public IP 할당
    └─ SSH 키 기반 접속
```

- 로컬에서 Terraform을 실행하면, AWS API를 통해 EC2가 생성된다.
    
- EC2는 퍼블릭 IP를 갖고, SSH 키를 이용해 접속할 수 있다.
    
- 이 과정에서 “내 손으로 만든 첫 번째 서버”를 경험하게 된다.
    

---

### Terraform 코드 예시

#### main.tf

```hcl
# 1. Provider 설정
provider "aws" {
  region = "ap-northeast-2" # 서울 리전
}

# 2. Key Pair 생성 (SSH 접속용)
resource "tls_private_key" "ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "deployer" {
  key_name   = "terraform-key"
  public_key = tls_private_key.ssh_key.public_key_openssh
}

resource "local_file" "private_key" {
  content         = tls_private_key.ssh_key.private_key_pem
  filename        = "terraform-key.pem"
  file_permission = "0400"
}

# 3. EC2 인스턴스 생성
resource "aws_instance" "example" {
  ami           = "ami-0c9c942bd7bf113a2" # Ubuntu 20.04 LTS
  instance_type = "t2.micro"
  key_name      = aws_key_pair.deployer.key_name

  tags = {
    Name = "terraform-ec2-basic"
  }
}
```

---

### 코드 해설

1. **Provider**: `ap-northeast-2` (서울 리전)에서 작업.
    
2. **Key Pair 생성**: Terraform이 자동으로 RSA 키를 만들어 AWS에 등록하고, 로컬에는 PEM 파일을 저장한다.
    
3. **EC2 인스턴스**: Ubuntu 20.04 기반 `t2.micro` 인스턴스를 생성한다.
    

---

### 실습 절차

1. 프로젝트 디렉토리 생성
    
    ```bash
    mkdir terraform-ec2 && cd terraform-ec2
    nano main.tf
    ```
    
2. 코드 입력 후 Terraform 실행
    
    ```bash
    terraform init
    terraform plan
    terraform apply
    ```
    
3. 실행 완료 후 확인
    
    - AWS 콘솔 → EC2 → Instances에서 `terraform-ec2-basic` 확인
        
    - 퍼블릭 IP 주소 복사
        
4. SSH 접속
    
    ```bash
    chmod 400 terraform-key.pem
    ssh -i terraform-key.pem ubuntu@<EC2_PUBLIC_IP>
    ```
    
    접속 후 `uname -a`, `lsb_release -a` 같은 명령으로 환경 확인.
    

---

### 문제 해결

- **ssh: Permission denied (publickey)**  
    → PEM 키 파일 권한(`chmod 400`) 확인.  
    → `key_name`과 실제 키 파일 일치 여부 확인.
    
- **AMI ID 에러 (InvalidAMIID.NotFound)**  
    → 지역마다 AMI ID가 다르므로, 서울 리전용 Ubuntu AMI를 확인해야 한다.
    
- **EC2는 생성되었지만 접속이 안 됨**  
    → 기본 보안 그룹이 22번 포트를 열지 않았을 수 있음. (2장에서 Security Group 설정을 본격 다룸)
    

---

### 학습 정리

- EC2는 AWS에서 가장 기본적인 서버 단위이며, IaC 학습의 출발점이다.
    
- Terraform 코드에서 **Provider, Key Pair, Resource**를 통해 인스턴스를 정의할 수 있다.
    
- 로컬에 저장된 PEM 키를 통해 안전하게 SSH 접속을 한다.
    
- `init → plan → apply → destroy`의 기본 워크플로우를 직접 경험하는 것이 중요하다.
    

---

### 연습 문제

1. `instance_type`을 `t3.micro`로 바꿔서 실행했을 때 성능/비용 차이를 확인해보라.
    
2. 태그에 `Environment = "Dev"`를 추가하고, AWS 콘솔에서 태그 기반으로 필터링해보라.
    
3. `terraform destroy` 후 같은 코드를 다시 실행했을 때 인스턴스 ID가 달라지는지 비교해보라.
    
