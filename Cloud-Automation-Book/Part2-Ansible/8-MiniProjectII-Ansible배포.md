
# 8. Mini Project II – Ansible 배포 자동화

## 8.1 Flask 앱 + DB 연결

### 왜 Mini Project가 필요한가

앞 장까지는 Ansible의 각 기능을 **단편적으로** 배웠다.

- 6장에서 Ansible 기본 문법,
    
- 7장에서 템플릿과 핸들러를 통한 배포 자동화.
    

이제는 이를 하나로 묶어 **실제 동작하는 애플리케이션 스택**을 만들어야 한다.  
Mini Project II의 목표는 단순하다.

1. EC2 서버에 Flask 애플리케이션을 배포하고,
    
2. RDS(MySQL)와 연결해 데이터를 읽고 쓰며,
    
3. 이 과정을 Ansible로 자동화한다.
    

---

### 아키텍처 개요

```
[로컬 Ansible 제어 노드]
   └── Playbook 실행
        ↓
[EC2 (Web, Public Subnet)]
   ├── Flask 설치 및 배포
   ├── app.py에 RDS 정보 주입
   └── 5000 포트에서 웹 서비스 실행
        ↓
[RDS MySQL (Private Subnet)]
   └── EC2 SG에서만 3306 허용
```

- Ansible이 EC2에 Flask 앱을 자동 배포한다.
    
- 앱은 템플릿을 통해 DB 정보(host, user, password, dbname)를 주입받는다.
    
- 사용자는 브라우저에서 Flask에 접속해 DB에 데이터를 저장하고 조회할 수 있다.
    

---

### 코드 예시

#### 1. Template (`templates/app.py.j2`)

```python
from flask import Flask, request
import mysql.connector

app = Flask(__name__)

# DB 연결
db = mysql.connector.connect(
    host="{{ db_host }}",
    user="{{ db_user }}",
    password="{{ db_password }}",
    database="{{ db_name }}"
)

@app.route("/")
def index():
    return "Hello, {{ env }}! Connected to DB: {{ db_host }}"

@app.route("/add", methods=["POST"])
def add():
    msg = request.form.get("msg", "no message")
    cursor = db.cursor()
    cursor.execute("INSERT INTO messages (msg) VALUES (%s)", (msg,))
    db.commit()
    return f"Inserted: {msg}"

@app.route("/list")
def list_messages():
    cursor = db.cursor()
    cursor.execute("SELECT * FROM messages")
    rows = cursor.fetchall()
    return {"messages": rows}

if __name__ == "__main__":
    app.run(host="0.0.0.0", port={{ app_port }})
```

---

#### 2. Playbook (`flask-db-playbook.yml`)

```yaml
- name: Deploy Flask App with DB
  hosts: web
  become: true
  vars:
    env: dev
    db_host: terraform-mysql.abc123.ap-northeast-2.rds.amazonaws.com
    db_user: admin
    db_password: password1234
    db_name: testdb
    app_port: 5000

  tasks:
    - name: Install system packages
      apt:
        name: [python3, python3-pip, python3-dev, default-libmysqlclient-dev]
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

#### 3. Handler (`roles/web/handlers/main.yml`)

```yaml
- name: Restart Flask
  shell: |
    pkill -f "python3 /home/ubuntu/flask-app/app.py" || true
    nohup python3 /home/ubuntu/flask-app/app.py > /home/ubuntu/flask-app/flask.log 2>&1 &
```

---

### 실습 절차

1. **템플릿 준비**  
    `templates/app.py.j2` 작성 (DB 변수 포함).
    
2. **Playbook 실행**
    
    ```bash
    ansible-playbook -i inventory.ini flask-db-playbook.yml
    ```
    
3. **DB 준비**  
    RDS MySQL에 접속해 DB 및 테이블 생성:
    
    ```sql
    CREATE DATABASE testdb;
    USE testdb;
    CREATE TABLE messages (id INT AUTO_INCREMENT PRIMARY KEY, msg VARCHAR(255));
    ```
    
4. **앱 테스트**
    
    - 브라우저 접속:
        
        ```
        http://<EC2_PUBLIC_IP>:5000/
        ```
        
    - 메시지 추가:
        
        ```bash
        curl -X POST -F "msg=HelloDB" http://<EC2_PUBLIC_IP>:5000/add
        ```
        
    - 메시지 조회:
        
        ```bash
        curl http://<EC2_PUBLIC_IP>:5000/list
        ```
        

---

### 문제 해결

- **Flask가 실행되지 않음**  
    → Handler가 정상 호출되었는지 `ansible-playbook` 로그 확인.
    
- **DB 연결 실패 (Access denied)**  
    → DB 사용자/비밀번호 확인, DB에 해당 계정 권한 부여 필요.
    
- **Connection timeout**  
    → RDS 보안 그룹에서 EC2 SG를 인바운드 허용했는지 확인.
    
- **POST 요청 실패**  
    → Flask 코드의 `methods=["POST"]` 누락 여부 점검.
    

---

### 학습 정리

- Flask와 RDS를 연결하면 단순 웹서버가 아니라 **실제 데이터 기반 애플리케이션**이 된다.
    
- Ansible의 Template을 통해 환경별 DB 정보 주입이 가능하다.
    
- Handler를 이용해 변경 시 자동 재시작이 가능하다.
    
- 이제 “인프라(Terraform) + 앱 배포(Ansible)”의 완전한 DevOps 흐름이 갖춰졌다.
    

---

### 연습 문제

1. Flask 앱의 `/add` 엔드포인트를 수정해 `username`, `message` 두 개의 컬럼을 저장하도록 변경하고 Playbook으로 다시 배포해보라.
    
2. Playbook 변수를 수정해 `app_port=8080`으로 실행하고, 보안 그룹에서 8080 포트를 열어 접속해보라.
    
3. `roles/db`를 새로 만들어 DB 초기화(테이블 생성)를 Ansible로 자동화해보라.
    
---
앞 절(8.1)에서 Flask 앱과 RDS를 연결했다면, 이제는 **로드밸런서를 붙여 고가용성과 확장성**을 실습하는 단계입니다. ALB(Application Load Balancer)는 AWS에서 가장 많이 사용하는 서비스 중 하나로, 다수의 EC2 인스턴스에 트래픽을 분산하고 장애 시에도 서비스가 중단되지 않게 보장합니다.

---

# 8. Mini Project II – Ansible 배포 자동화

## 8.2 ALB 연동 테스트

### 왜 ALB를 붙이는가

단일 EC2 서버는 언제든 장애로 다운될 수 있다. 운영 환경에서 이런 단일 서버 구조는 매우 위험하다.

- EC2가 다운되면 서비스 전체가 중단된다.
    
- 트래픽이 많아지면 하나의 인스턴스로는 감당이 안 된다.
    

이 문제를 해결하기 위해 **로드밸런서(ALB)**가 필요하다.

- 다수의 인스턴스에 트래픽을 분산.
    
- 인스턴스 헬스체크를 통해 문제가 있는 서버는 자동 제외.
    
- HTTPS 인증서를 붙여 보안 강화도 가능.
    

이번 절에서는 Flask 앱을 2개 이상의 EC2에 배포하고, ALB를 통해 접속하는 테스트를 수행한다.

---

### 아키텍처 개요

```
사용자 브라우저
      ↓
[ALB: 80 → 5000 포트 포워딩]
      ↓
 ┌──────────────┐
 │ EC2 #1 (Flask + DB 연결) │
 └──────────────┘
 ┌──────────────┐
 │ EC2 #2 (Flask + DB 연결) │
 └──────────────┘
      ↓
[RDS MySQL]
```

- ALB가 80번 포트에서 들어오는 요청을 받아 Flask 인스턴스의 5000 포트로 전달.
    
- 두 대의 EC2 중 하나가 장애가 나도, 정상 인스턴스로 요청이 전달된다.
    

---

### 코드 예시

#### Terraform (ALB 생성 부분)

```hcl
resource "aws_lb" "app_alb" {
  name               = "flask-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = aws_subnet.public[*].id
}

resource "aws_lb_target_group" "flask_tg" {
  name     = "flask-tg"
  port     = 5000
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id

  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app_alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.flask_tg.arn
  }
}

resource "aws_lb_target_group_attachment" "flask_attach" {
  count            = length(aws_instance.web)
  target_group_arn = aws_lb_target_group.flask_tg.arn
  target_id        = aws_instance.web[count.index].id
  port             = 5000
}
```

---

#### Ansible Playbook (Flask 앱 배포, 동일하게 여러 인스턴스에 적용)

```yaml
- name: Deploy Flask app with DB and ALB support
  hosts: web
  become: true
  vars:
    db_host: terraform-mysql.abc123.ap-northeast-2.rds.amazonaws.com
    db_user: admin
    db_password: password1234
    db_name: testdb
    app_port: 5000

  tasks:
    - name: Install Flask and MySQL connector
      apt:
        name: [python3, python3-pip, default-libmysqlclient-dev]
        state: present
        update_cache: yes

    - name: Install Python packages
      pip:
        name: [flask, mysql-connector-python]

    - name: Deploy app.py template
      template:
        src: templates/app.py.j2
        dest: /home/ubuntu/flask-app/app.py
        owner: ubuntu
        group: ubuntu
        mode: '0644'
      notify: Restart Flask
```

---

#### Handler (Flask 재시작)

```yaml
- name: Restart Flask
  shell: |
    pkill -f "python3 /home/ubuntu/flask-app/app.py" || true
    nohup python3 /home/ubuntu/flask-app/app.py > /home/ubuntu/flask-app/flask.log 2>&1 &
```

---

### 실습 절차

1. **Terraform으로 ALB 생성**
    
    - ALB, Target Group, Listener, Attachment까지 구성.
        
2. **EC2 두 대 이상 생성**
    
    - Terraform의 `count`를 이용해 EC2 인스턴스를 늘린다.
        
3. **Ansible Playbook 실행**
    
    - 모든 EC2(`hosts: web`)에 Flask 앱과 DB 연결을 배포.
        
4. **ALB DNS 접속**
    
    - Terraform 출력에서 ALB DNS를 확인:
        
        ```bash
        terraform output alb_dns_name
        ```
        
    - 브라우저 접속:
        
        ```
        http://<ALB_DNS_NAME>/
        ```
        
5. **부하 분산 확인**
    
    - 여러 번 새로고침하면 EC2 #1, #2에서 번갈아 응답이 온다.
        
    - `/add`, `/list` 요청도 정상적으로 DB와 연동되는지 확인.
        

---

### 문제 해결

- **ALB DNS는 접속되는데 페이지가 안 뜸**  
    → Target Group 상태 확인. 헬스체크가 실패하면 인스턴스가 제외됨.  
    → Flask가 0.0.0.0:5000에서 실행되고 있는지 확인.
    
- **포트 5000 접속 불가**  
    → EC2 보안 그룹에 ALB SG에서 오는 5000 인바운드 열렸는지 확인.
    
- **RDS 연결 실패**  
    → RDS 보안 그룹에서 EC2 SG만 허용했는지 점검.
    

---

### 학습 정리

- ALB를 붙이면 단일 서버가 아닌 **확장 가능한 아키텍처**가 된다.
    
- 헬스체크를 통해 장애 서버를 자동으로 제외한다.
    
- Ansible을 활용해 여러 서버에 동시에 Flask 앱을 배포할 수 있다.
    
- Terraform과 Ansible이 협력해 **인프라 + 배포 자동화**를 완성한다.
    

---

### 연습 문제

1. ALB를 443 포트(HTTPS)로 확장하고, ACM 인증서를 붙여보라.
    
2. Flask 앱을 3대 이상 배포하고, Target Group 상태가 정상인지 확인하라.
    
3. `/list` 요청 시 EC2 인스턴스 ID를 함께 반환하도록 Flask 코드를 수정해, 부하 분산 동작을 눈으로 확인해보라.
    


---

# 8. Mini Project II – Ansible 배포 자동화

## 8.3 실습 과제 및 확장 아이디어

### 왜 과제가 필요한가

자동화 기술은 **직접 손으로 바꾸고 실험할 때** 진짜 지식이 된다. 단순히 주어진 코드를 실행하는 것만으로는 “흉내 내기”에 그칠 수 있다.  
이 장에서는 학습자가 스스로 응용할 수 있도록 몇 가지 과제를 제시한다. 이 과제는 실제 산업 현장에서 자주 요구되는 시나리오를 기반으로 하며, 이를 풀어가면서 Ansible과 Terraform의 이해도가 더욱 깊어진다.

---

### 아키텍처 복습

```
사용자 → ALB(80) → EC2(Flask App, 다수) → RDS(MySQL)
```

- Terraform: 인프라 생성 (VPC, EC2, RDS, ALB)
    
- Ansible: 애플리케이션 배포 (Flask + DB 연결, 자동 재시작)
    
- ALB: 트래픽 분산 및 고가용성 보장
    

이 구조를 기반으로 과제를 수행한다.

---

### 과제 1: 환경별 설정 분리

#### 요구사항

- 현재 Playbook은 `dev` 환경만 가정했다.
    
- `prod` 환경을 추가하여, DB 연결 정보와 Flask 포트를 분리하라.
    

#### 코드 예시

`group_vars/dev.yml`

```yaml
env: dev
db_host: terraform-mysql-dev.abc123.ap-northeast-2.rds.amazonaws.com
db_user: admin
db_password: devpass
db_name: testdb
app_port: 5000
```

`group_vars/prod.yml`

```yaml
env: prod
db_host: terraform-mysql-prod.abc123.ap-northeast-2.rds.amazonaws.com
db_user: admin
db_password: prodpass
db_name: prod_db
app_port: 8080
```

실행 방법:

```bash
ansible-playbook -i inventory.ini flask-db-playbook.yml -e "env=prod"
```

→ 환경에 따라 다른 설정이 적용되는지 확인한다.

---

### 과제 2: systemd 서비스로 Flask 관리

#### 요구사항

- 현재는 `nohup` + `pkill`로 Flask를 재시작한다.
    
- 운영 환경에서는 **systemd 서비스**로 Flask를 관리해야 안정적이다.
    

#### 코드 예시

```yaml
- name: Deploy systemd service for Flask
  copy:
    dest: /etc/systemd/system/flask.service
    content: |
      [Unit]
      Description=Flask App
      After=network.target

      [Service]
      User=ubuntu
      ExecStart=/usr/bin/python3 /home/ubuntu/flask-app/app.py
      Restart=always

      [Install]
      WantedBy=multi-user.target
  notify: Restart Flask Service

- name: Enable and start Flask service
  systemd:
    name: flask
    state: started
    enabled: true
```

Handler:

```yaml
- name: Restart Flask Service
  systemd:
    name: flask
    state: restarted
```

→ 서버가 재부팅되어도 Flask가 자동 실행되는지 확인한다.

---

### 과제 3: ALB HTTPS 확장

#### 요구사항

- 현재는 ALB가 80번 포트(HTTP)만 사용한다.
    
- ACM(AWS Certificate Manager)을 활용해 HTTPS(443)를 적용하라.
    

#### 아이디어

1. AWS ACM에서 무료 SSL 인증서 발급.
    
2. Terraform `aws_lb_listener` 리소스에 HTTPS(443) 리스너 추가.
    
3. ALB DNS로 접속 시 `https://` 접속이 가능한지 확인.
    

---

### 과제 4: 다중 노드 DB 연동

#### 요구사항

- RDS에 **Read Replica**를 추가하고,
    
- Flask 앱에서 `/read` API는 Replica를, `/write` API는 Master를 사용하게 분리하라.
    

#### 아이디어

- Jinja2 템플릿에 `db_host_read` 변수를 추가.
    
- Playbook에서 Replica와 Master DB를 분리 주입.
    

---

### 확장 아이디어

1. **CI/CD 연동**
    
    - GitHub Actions로 Playbook을 자동 실행.
        
    - 코드 Push → Terraform 인프라 업데이트 → Ansible 앱 배포 자동화.
        
2. **DevSecOps 확장**
    
    - Trivy, Checkov 같은 보안 도구를 추가해 IaC와 애플리케이션을 자동 점검.
        
    - 보안 취약점 보고서를 PDF로 자동 생성.
        
3. **Kubernetes 확장**
    
    - EC2 대신 EKS(Kubernetes)에 Flask 앱을 배포.
        
    - Ansible 대신 Helm Chart를 사용해 배포 자동화.
        

---

### 학습 정리

- Mini Project II를 통해 인프라와 앱 배포를 **완전 자동화**할 수 있었다.
    
- 이번 절에서 제시한 과제를 수행하면, 단순 실습을 넘어서 **운영 수준의 아키텍처**를 경험할 수 있다.
    
- 환경 분리, 서비스 관리, HTTPS 보안, DB 확장 등은 실제 기업 환경에서 반드시 필요한 주제다.
    

---

### 연습 문제

1. Flask 앱을 `/api/health` 엔드포인트로 헬스체크하도록 수정하고, ALB의 헬스체크 경로도 변경해보라.
    
2. `ansible-vault`를 활용해 DB 비밀번호를 암호화하고 Playbook에서 불러와 실행되도록 해보라.
    
3. ALB 대신 Nginx 리버스 프록시를 EC2에 설치해 부하 분산을 흉내 내보라.
    


---

# 8장 마무리 요약

이번 장에서는 지금까지 배운 Terraform과 Ansible의 개념을 **실제 프로젝트 형태**로 종합해 보았다.  
Terraform이 인프라를 자동화한다면, Ansible은 그 위에서 **애플리케이션을 배포하고 실행 환경을 자동화**하는 역할을 한다. 이 두 가지가 결합될 때 진정한 DevOps 자동화가 실현된다.

---

### 1️⃣ Flask + DB 연결 (8.1)

- EC2에 Flask 앱을 배포하고 RDS(MySQL)와 연결.
    
- Ansible의 Template 기능으로 DB 접속 정보를 동적으로 주입.
    
- Handler를 통해 코드 변경 시 자동 재시작.  
    👉 “단순 웹서버 → 데이터 기반 애플리케이션”으로 확장.
    

---

### 2️⃣ ALB 연동 테스트 (8.2)

- Application Load Balancer를 추가해 트래픽을 다수의 EC2로 분산.
    
- 헬스체크를 통해 장애 서버 자동 제외.
    
- Terraform과 Ansible을 함께 사용하여 **확장성과 고가용성**을 갖춘 구조 실습.  
    👉 운영 환경에 가까운 아키텍처 체험.
    

---

### 3️⃣ 실습 과제 및 확장 아이디어 (8.3)

- 환경별(dev/prod) 설정 분리.
    
- systemd 서비스 등록으로 안정적 운영.
    
- ALB HTTPS 적용 및 보안 확장.
    
- DB Read Replica를 활용한 읽기/쓰기 분리.
    
- CI/CD, DevSecOps, Kubernetes로의 확장 가능성 제시.  
    👉 “따라 하기”에서 벗어나, **스스로 설계하고 개선하는 능력**을 키우는 단계.
    

---

### 이 장에서 얻은 핵심 교훈

1. **Terraform + Ansible의 시너지**
    
    - Terraform: 인프라 정의와 생성.
        
    - Ansible: 애플리케이션 설치와 배포.
        
    - 두 도구가 결합될 때 운영 효율성과 안정성이 극대화된다.
        
2. **자동화는 반복 가능한 구조**
    
    - 같은 코드를 여러 번 실행해도 결과가 일관되게 유지된다.
        
    - 수동 작업에서 발생하는 오류를 줄이고, 재현 가능성을 높인다.
        
3. **확장은 끝이 없다**
    
    - ALB, HTTPS, Replica, CI/CD 등 다양한 확장 아이디어를 통해 실무 환경으로 발전시킬 수 있다.
        
    - 이번 장에서 배운 기본기를 응용해 자신만의 아키텍처를 계속 만들어 가는 것이 중요하다.
        

---

### 다음 장(9장) 예고

9장에서는 **GitHub Actions 기반 CI/CD**를 다룬다.  
여기서는 지금까지 구축한 Terraform + Ansible 배포 과정을 GitHub와 연결해 **코드 Push → 자동 배포**가 일어나는 파이프라인을 직접 구현한다.  
이는 DevOps의 핵심인 **지속적 통합(Continuous Integration)과 지속적 배포(Continuous Delivery)**를 체험하는 중요한 단계가 될 것이다.

