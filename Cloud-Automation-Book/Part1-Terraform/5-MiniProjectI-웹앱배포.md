
# 5. Mini Project I – 웹앱 배포

---

## 5.1 Flask 앱 자동 배포

### 왜 Flask를 사용하는가

지금까지 우리는 네트워크와 인프라 리소스만 다루었다. 하지만 독자가 체감하기에는 **“웹 브라우저를 열고 내가 만든 앱이 응답하는 경험”**이 필요하다. Flask는 가볍고 설치가 쉬우며, 단 몇 줄의 코드로 웹서버를 실행할 수 있기 때문에 학습용 예제에 최적이다.

Flask를 EC2에 올리고, 이를 Terraform의 `user_data` 스크립트로 자동화하면, **사람이 직접 접속해 명령어를 입력할 필요 없이 앱이 자동 배포되는 전체 과정**을 경험할 수 있다.

---

### 아키텍처 개요

```
사용자 브라우저
    ↓
ALB (80포트)
    ↓
EC2 (Flask 앱 실행)
```

- 사용자는 ALB의 DNS 주소로 접속한다.
    
- ALB는 트래픽을 EC2 인스턴스로 전달한다.
    
- EC2에서는 Flask 앱이 항상 실행되며 “Hello” 메시지를 반환한다.
    

---

### Flask 앱 코드

`app.py` (EC2 내부에 자동으로 배포됨)

```python
from flask import Flask
import socket

app = Flask(__name__)

@app.route("/")
def index():
    hostname = socket.gethostname()
    return f"Hello from Flask on {hostname}!"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=80)
```

이 앱은 단순히 현재 서버의 호스트명을 반환한다. 브라우저에서 새로고침할 때 서버가 여러 대라면 응답이 번갈아 표시된다. 이는 로드밸런싱을 확인하는 좋은 방법이 된다.

---

### EC2 초기화 스크립트

Terraform에서 EC2를 생성할 때 `user_data`에 스크립트를 지정하면, 인스턴스가 처음 부팅될 때 자동 실행된다.

`install_flask.sh`

```bash
#!/bin/bash
sudo apt-get update -y
sudo apt-get install -y python3-pip
pip3 install flask

# 앱 디렉토리 생성
mkdir -p /home/ubuntu/flaskapp
cd /home/ubuntu/flaskapp

# Flask 앱 작성
cat <<EOT > app.py
from flask import Flask
import socket

app = Flask(__name__)

@app.route("/")
def index():
    hostname = socket.gethostname()
    return f"Hello from Flask on {hostname}!"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=80)
EOT

# Flask 실행 (백그라운드 실행)
nohup python3 app.py > app.log 2>&1 &
```

이 스크립트는 EC2가 부팅되면 자동으로 실행되어 Flask 서버가 바로 올라온다.

---

### Terraform 코드

```hcl
resource "aws_instance" "flask_app" {
  ami                         = "ami-0c9c942bd7bf113a2" # Ubuntu 20.04
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_a.id
  vpc_security_group_ids      = [aws_security_group.web_sg.id] # 22, 80 허용
  associate_public_ip_address = true
  key_name                    = aws_key_pair.deployer.key_name

  user_data = file("install_flask.sh")

  tags = {
    Name = "flask-app"
  }
}
```

여기서 `user_data`에 `install_flask.sh`를 넣어 EC2가 자동으로 Flask 앱을 실행하도록 했다.

---

### 실습 절차

1. `install_flask.sh`를 작성한다.
    
2. `main.tf`에 EC2 리소스를 추가한다.
    
3. Terraform 실행:
    
    ```bash
    terraform init
    terraform plan
    terraform apply
    ```
    
4. 배포가 완료되면 ALB의 DNS 이름을 확인한다.
    
5. 브라우저에서 접속:
    
    ```
    http://<ALB_DNS_NAME>
    ```
    
    → “Hello from Flask on ip-…” 메시지가 표시되면 성공이다.
    

---

### 흔히 겪는 문제와 해결

- **접속이 안 됨 (Connection refused)**  
    → EC2 보안 그룹에서 80 포트가 열려 있는지 확인한다.
    
- **502 Bad Gateway (ALB 오류)**  
    → Flask 앱이 정상 실행되지 않았을 가능성이 있다.  
    → `ssh`로 접속 후 `ps aux | grep flask`로 프로세스 확인, `tail -f app.log`로 로그 확인.
    
- **Permission denied (SSH 접속 불가)**  
    → PEM 파일 권한(`chmod 400`)을 다시 확인하거나, AMI에 맞는 사용자 계정명(`ubuntu`/`ec2-user`)을 사용했는지 점검한다.
    

---

### 학습 포인트

- **Flask와 같은 경량 프레임워크**는 학습용 웹앱 배포에 적합하다.
    
- **Terraform + user_data**를 활용하면 서버 초기화와 앱 실행을 사람이 개입하지 않고 자동화할 수 있다.
    
- **ALB와 연결**하면 단일 서버가 아니라 실제 서비스처럼 외부 요청을 처리할 수 있다.
    
- 여기서 경험한 패턴은 이후 CI/CD와 DevOps 자동화의 기본 뼈대가 된다.
    

---

### 연습 문제

1. Flask 앱에 `/health` 엔드포인트를 추가해 “OK” 문자열을 반환하도록 구현하라.
    
2. `install_flask.sh`에 `git clone` 명령을 추가해, 외부 GitHub 저장소의 Flask 앱을 자동 배포하도록 바꿔보라.
    
3. EC2를 두 대 이상 생성하고 ALB Target Group에 모두 연결해라. 새로고침 시 다른 서버의 응답이 번갈아 표시되는지 확인하라.
    

---

# 5. Mini Project I – 웹앱 배포

## 5.2 EC2 + RDS + ALB 통합

### 왜 통합이 필요한가

앞에서 우리는 개별 요소들을 단계적으로 만들었다.

- EC2 위에서 Flask 앱이 구동되고,
    
- RDS(MySQL)에 데이터가 안전하게 저장되며,
    
- ALB가 외부 트래픽을 받아 분산 처리한다.
    

하지만 이들은 아직 **따로 노는 퍼즐 조각**과 같다. ALB는 단순히 포트를 열어줄 뿐, EC2에서 애플리케이션이 정상적으로 응답하지 않으면 무용지물이다. RDS도 EC2에서 연결하지 않으면 그저 혼자 있는 DB일 뿐이다.

따라서 이 절의 목표는 **EC2 + RDS + ALB를 하나의 유기적인 애플리케이션 아키텍처로 통합**하는 것이다. 이것이 바로 실무에서 흔히 말하는 **3-Tier 구조(웹/앱 – DB – 로드밸런서)**의 첫걸음이다.

---

### 아키텍처의 큰 그림

```
[사용자 브라우저]
   ↓
[ALB] (80 포트 Listener)
   ↓
[Target Group]
   ├── EC2 #1 (Flask 앱, RDS 연동)
   └── EC2 #2 (Flask 앱, RDS 연동)
        ↓
     [RDS: MySQL (Private Subnet)]
```

- ALB: 트래픽을 받아 적절한 EC2로 전달.
    
- EC2: Flask 앱을 실행하고 DB 쿼리를 처리.
    
- RDS: 데이터를 안전하게 저장하고 관리.
    

---

### 자동화 설계: EC2가 스스로 DB를 안다

문제는 EC2 인스턴스가 시작될 때 “내가 접속해야 할 DB가 어디에 있는지”를 어떻게 알 수 있느냐이다.  
이를 위해 Terraform의 `templatefile` 기능을 사용한다. Terraform은 RDS의 **엔드포인트 주소**를 알아내고, 그 값을 EC2의 `user_data` 스크립트 안에 **환경 변수**로 삽입한다. 이렇게 하면 새로 띄운 서버라도 자동으로 DB 정보를 알고 실행된다.

---

### 코드 – 주요 부분 발췌

**EC2 생성 (Flask + RDS 연동)**

```hcl
resource "aws_instance" "flask_app" {
  ami                         = "ami-0c9c942bd7bf113a2"
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_a.id
  vpc_security_group_ids      = [aws_security_group.web_sg.id]
  associate_public_ip_address = true
  key_name                    = aws_key_pair.deployer.key_name

  # RDS Endpoint를 user_data에 삽입
  user_data = templatefile("install_flask.sh", {
    db_endpoint = aws_db_instance.mysql.address
  })

  tags = {
    Name = "flask-app"
  }
}
```

**Flask 초기화 스크립트 (`install_flask.sh`)**

```bash
#!/bin/bash
sudo apt-get update -y
sudo apt-get install -y python3-pip python3-dev
pip3 install flask pymysql

mkdir -p /home/ubuntu/flaskapp
cd /home/ubuntu/flaskapp

cat <<EOT > app.py
from flask import Flask
import pymysql, socket, os

app = Flask(__name__)
DB_HOST = "${db_endpoint}"
DB_USER = "admin"
DB_PASS = "Passw0rd123!"
DB_NAME = "sajuapp"

@app.route("/")
def index():
    hostname = socket.gethostname()
    return f"Hello from Flask on {hostname}"

@app.route("/users")
def users():
    try:
        conn = pymysql.connect(host=DB_HOST, user=DB_USER, password=DB_PASS, database=DB_NAME)
        cur = conn.cursor()
        cur.execute("SELECT NOW();")
        result = cur.fetchone()
        return f"DB Connected! Current Time: {result[0]}"
    except Exception as e:
        return f"DB Connection Failed: {e}"
EOT

nohup python3 app.py > app.log 2>&1 &
```

**Target Group Attachment (ALB와 EC2 연결)**

```hcl
resource "aws_lb_target_group_attachment" "ec2_attach" {
  target_group_arn = aws_lb_target_group.app_tg.arn
  target_id        = aws_instance.flask_app.id
  port             = 80
}
```

---

### 실습 절차

1. 스크립트(`install_flask.sh`)와 Terraform 코드 작성.
    
2. 실행:
    
    ```bash
    terraform init
    terraform plan
    terraform apply
    ```
    
3. ALB DNS 주소 확인 (예: `terraform-alb-123456.ap-northeast-2.elb.amazonaws.com`).
    
4. 브라우저 접속:
    
    - `/` : EC2 인스턴스의 호스트명이 번갈아 출력되는지 확인 → 로드밸런싱 검증.
        
    - `/users` : DB와 연결되어 현재 시간이 표시되는지 확인 → RDS 연동 검증.
        

---

### 흔히 겪는 문제와 해결

- **ALB에 접속했는데 502 Bad Gateway**  
    → EC2의 Security Group에서 80포트가 열려 있는지 확인.  
    → Flask 앱이 root 권한 없이 80포트를 못 열었다면 `5000`번으로 바꾸고 Target Group도 수정해야 함.
    
- **DB 연결 실패**  
    → RDS Security Group에 EC2 SG가 허용되어 있는지 확인.  
    → 비밀번호가 잘못되면 `Access denied for user` 에러 발생.
    
- **ALB Healthy 상태가 안 됨**  
    → Health Check 경로(`/`)에 앱이 응답하는지 확인.  
    → 앱 실행 로그(`app.log`)에서 에러 메시지를 살펴본다.
    

---

### 학습 포인트

- EC2, RDS, ALB가 하나로 묶여야 비로소 **웹 애플리케이션 아키텍처**가 된다.
    
- Terraform의 `templatefile`을 활용하면, RDS 엔드포인트를 EC2 초기 설정에 자동 삽입할 수 있다.
    
- ALB와 Target Group은 단순한 네트워크 장치가 아니라, 애플리케이션 헬스 체크까지 포함한 지능적인 분산 계층이다.
    
- 모든 구성을 코드로 기록해두면, 언제든지 재현 가능한 “불변 인프라”를 만들 수 있다.
    

---

### 연습 문제

1. EC2 인스턴스를 두 대 이상 생성하고 Target Group에 모두 붙여라. `/` 페이지 새로고침 시 결과가 번갈아 출력되는지 확인하라.
    
2. Flask 앱에 `/insert` 라우트를 추가해 DB에 임의 데이터를 저장하고, `/users` 라우트에서 이를 조회해보라.
    
3. ALB Listener Rule을 추가하여 `/api` 요청은 특정 EC2 그룹으로만 전달되도록 해보라.
    


---

# 5. Mini Project I – 웹앱 배포

## 5.3 Key Pair 및 SSH 자동화

### 왜 ‘키 페어’부터 정리하는가

EC2에 올라간 애플리케이션은 곧 “운영 중인 서버”가 된다. 운영 서버에 접근하는 통로는 두 가지다. (1) 웹 트래픽은 ALB를 통해 들어와 앱으로 흘러가고, (2) 운영자는 **SSH**로 서버에 접속해 로그를 보고, 설정을 바꾸고, 문제를 진단한다. 첫 번째 통로는 이미 4장에서 만들었다. 이제 두 번째 통로—운영자 접근—를 **예측 가능하고, 자동화되고, 감사 가능한 방식**으로 여닫아야 한다. 그 핵심이 **Key Pair**다.

SSH는 대체로 비밀번호를 쓰지 않는다. 비밀번호는 추측·탈취 위험이 크고 감사도 어렵다. 대신, **공개키/개인키**로 인증한다. **공개키**는 AWS에 등록되어 EC2 인스턴스에 배포되고, **개인키**는 운영자 로컬에만 보관된다. “내 손에 있는 개인키가 곧 신분증”이 된다. 우리는 이 전 과정을 Terraform으로 **일관되게 재현**할 수 있어야 한다.

---

### 자동화의 설계: ‘생성 → 등록 → 배포 → 사용’

키 자동화는 네 단계로 생각하면 정리가 된다.

1. **생성**: Terraform이 로컬에서 새 개인키/공개키 쌍을 만든다.
    
2. **등록**: 공개키를 AWS에 **Key Pair**로 등록한다.
    
3. **배포**: EC2 리소스에 `key_name`을 연결해, 인스턴스에 해당 공개키를 심는다.
    
4. **사용**: 로컬에 저장된 **개인키(.pem)**로 SSH 접속을 수행한다.
    

이 네 단계를 하나의 Terraform 계획(plan) 안에서 끝내면, “같은 코드를 적용하는 누구나 같은 방식으로 접속”하게 된다. 이것이 팀 운영의 표준이고, 나중에 감사(누가 언제 무엇을 바꿨는가)에도 유리하다.

---

### 코드: 파일을 나눠 깔끔하게

한 번에 이해하기 쉽도록 파일을 나눠보자. (이미 이전 장의 VPC/EC2 코드가 있다고 가정한다.)

**`versions.tf` – 프로바이더 선언**

```hcl
terraform {
  required_providers {
    aws   = { source = "hashicorp/aws",   version = "~> 5.0" }
    tls   = { source = "hashicorp/tls",   version = "~> 4.0" }
    local = { source = "hashicorp/local", version = "~> 2.0" }
  }
}

provider "aws" {
  region = var.region
}
```

**`variables.tf` – 기본 변수**

```hcl
variable "region"          { default = "ap-northeast-2" }
variable "key_name"        { default = "terraform-key" }
variable "private_key_path"{ default = "terraform-key.pem" }
```

**`keypair.tf` – 키 생성/등록/저장**

```hcl
# 1) 로컬에서 RSA 4096 비트 개인키/공개키 생성
resource "tls_private_key" "ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# 2) 공개키를 AWS Key Pair로 등록
resource "aws_key_pair" "deployer" {
  key_name   = var.key_name
  public_key = tls_private_key.ssh_key.public_key_openssh
}

# 3) 개인키를 로컬 파일로 저장 (권한 0400)
resource "local_file" "private_key_pem" {
  filename        = var.private_key_path
  content         = tls_private_key.ssh_key.private_key_pem
  file_permission = "0400"
}
```

**`ec2.tf` – EC2에 키 연결 (핵심은 key_name)**

```hcl
resource "aws_instance" "flask_app" {
  ami                         = "ami-0c9c942bd7bf113a2" # Ubuntu 20.04
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_a.id
  vpc_security_group_ids      = [aws_security_group.web_sg.id] # 22, 80 허용
  associate_public_ip_address = true

  # 여기! EC2에 어떤 키로 접근할지 지정
  key_name = aws_key_pair.deployer.key_name

  user_data = templatefile("install_flask.sh", {
    db_endpoint = aws_db_instance.mysql.address
  })

  tags = { Name = "flask-app" }
}
```

**`outputs.tf` – 접속 가이드 출력**

```hcl
output "ssh_command" {
  value       = "ssh -i ${var.private_key_path} ubuntu@${aws_instance.flask_app.public_ip}"
  description = "이 명령을 그대로 복사해 SSH로 접속하세요 (Ubuntu AMI 기준)."
}
```

여기까지가 ‘생성→등록→배포→사용’의 자동화 골격이다. 적용은 익숙한 세 줄이면 된다.

```bash
terraform init
terraform plan
terraform apply
```

적용이 끝나면 현재 디렉터리에 `terraform-key.pem`이 생겨 있고(권한 0400), 출력에 **ssh 명령**이 친절히 안내된다.

---

### 실습: 실제 접속과 첫 검증

먼저 PEM 파일의 권한을 한 번 더 안전하게 조여 두자. (Mac/Linux)

```bash
chmod 400 terraform-key.pem
```

다음은 Terraform이 안내한 접속 명령을 그대로 실행한다.

```bash
ssh -i terraform-key.pem ubuntu@<EC2_PUBLIC_IP>
```

- **사용자 이름**은 AMI마다 다르다. Ubuntu는 `ubuntu`, Amazon Linux 2는 `ec2-user`, RHEL은 `ec2-user` 또는 `root`가 일반적이다. 우리가 쓴 예시는 Ubuntu 기준이다.
    
- 접속에 성공하면 `whoami`로 사용자, `hostnamectl`로 호스트 정보를 확인한다.
    
- 애플리케이션 로그는 5.1에서 `nohup`으로 실행한 경우 `~/flaskapp/app.log` 같은 곳에 쌓인다. 간단히 `tail -f app.log`로 확인하자.
    

> 참고: **user_data는 기본적으로 root로 실행**된다. 그래서 80번 포트 바인딩도 오류 없이 된다. 반면, SSH로 들어와 **ubuntu 사용자**로 직접 `python3 app.py`를 띄우면 80/tcp는 root 권한이 필요하므로 실패한다. 운영 절차를 정할 때 이 차이를 명확히 인지해 두자.

---

### 자주 막히는 지점, 이렇게 풀자

- **Permission denied (publickey)**  
    ① SG 인바운드에 22/tcp가 열렸는지, ② AMI 사용자명을 맞게 썼는지(Ubuntu ↔ ec2-user), ③ 다른 키로 접속 시도 중은 아닌지 확인한다.
    
- **UNPROTECTED PRIVATE KEY FILE!**  
    PEM 파일 권한이 헐겁다. `chmod 400 terraform-key.pem`으로 조인다.
    
- **Public IP 없음**  
    퍼블릭 서브넷이어도 `associate_public_ip_address = true`가 빠지면 IP가 없을 수 있다. 또는 NAT/프라이빗 구성이라면 바스천이나 **SSM Session Manager**로 들어가야 한다.
    
- **키 바꿨는데 접속이 안 됨**  
    기존 인스턴스에 **이미 심긴 authorized_keys**는 바뀌지 않는다. 새 키를 쓰려면 인스턴스를 재생성하거나(무중단이 중요하면 롤링), SSM으로 들어가 수동 반영이 필요하다.
    

---

### 보안 메모: ‘편의’보다 ‘원칙’을 먼저

- **PEM은 절대 Git에 올리지 않는다.** `.gitignore`에 추가한다.
    
    ```
    terraform-key.pem
    ```
    
- 개인키는 팀 드라이브에 두지 말고, 개인 홈 디렉터리(예: `~/.ssh/`)에 두고 권한을 묶는다.
    
- 장기적으로는 **ED25519** 같은 현대적 키 알고리즘과 **키 순환(rotate)** 정책을 고려하자. (본 예시는 호환성 넓은 RSA 4096을 사용)
    
- 공공기관/기업 환경이라면 SSH 대신 **AWS Systems Manager Session Manager(SSM)**로 “에이전트 기반, 키 없는 접속”을 표준으로 삼는 경우가 많다. 감사와 접근 제어가 수월하다.
    

---

### 전체 흐름, 다시 한 컷

1. Terraform이 RSA 키를 만들고 → 2) 공개키를 AWS에 등록 → 3) EC2가 그 공개키를 신뢰 → 4) 로컬의 PEM으로만 문이 열린다.  
    접속 권한은 코드가 결정하고, 기록은 Git이 남긴다. 이 일관성이 운영 품질을 좌우한다.
    

---

### 마무리 점검(체크리스트)

-  `aws_key_pair.deployer.key_name`이 EC2 `key_name`에 연결되었나
    
-  보안 그룹이 22/tcp를 내 IP(또는 허용 범위)에서 열었나
    
-  `terraform-key.pem` 권한이 0400인가
    
-  출력된 `ssh_command`로 실제 접속되는가
    
-  (선택) SSM으로의 전환 가능성을 염두에 두었나
    

---

### 연습 문제

1. `var.key_name`을 `book-demo-key`로, `var.private_key_path`를 `~/.ssh/book-demo-key.pem`으로 바꾸고 재적용해 접속해 보라.
    
2. 같은 키로 **멀티 AZ에 있는 두 EC2** 모두 접속해 본다. 키가 계정 단위가 아니라 **인스턴스 단위**로 어떻게 적용되는지 체감해 보라.
    
3. SSH 22/tcp를 0.0.0.0/0로 열었다면 **당장** 자신의 공인 IP만 허용하도록 좁히고, 접속이 끊어지지 않는지 테스트하라.
    

---

이로써 **운영자 접근 채널(SSH)**까지 코드로 규격화했다. 이제 팀원이 바뀌어도, 환경이 달라져도, “같은 코드 → 같은 키 → 같은 절차”가 보장된다. 다음 절로 넘어가면 이 3-티어를 실제 운영 흐름에 맞춰 점검·개선하는 감각을 더하게 될 것이다.