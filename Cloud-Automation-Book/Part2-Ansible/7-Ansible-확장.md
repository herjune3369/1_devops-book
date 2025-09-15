

# 7. Ansible 확장

## 7.1 Template(Jinja2), Handler

### 왜 Template과 Handler가 필요한가

앞 절(6.2)에서는 Flask 앱을 단순히 `copy` 모듈로 서버에 배포했다. 하지만 실제 환경에서는 **환경별로 달라지는 설정 값**이 존재한다.

- 개발 환경(dev)과 운영 환경(prod)은 DB 주소가 다를 수 있다.
    
- 서비스 포트, 로그 경로, API Key 같은 값도 환경마다 달라진다.
    

만약 설정 파일을 환경별로 따로 관리한다면, 유지보수가 어렵고 실수 가능성이 커진다. 이 문제를 해결하는 방법이 **템플릿(Template)**이다.

또한 앱이나 서비스가 새로 배포되었을 때는 **서비스 재시작**이 필요하다. 매번 무조건 재시작하면 비효율적이다. 특정 작업이 변경되었을 때만 후속 동작이 일어나도록 하는 기능이 바로 **핸들러(Handler)**다.

---

### 개념 정리

1. **Template (Jinja2 문법)**
    
    - 설정 파일을 변수 기반으로 동적으로 생성.
        
    - 예: `{{ db_host }}`, `{{ db_user }}` 같은 변수를 Playbook이나 Inventory에서 주입.
        
    - 파일 변경이 있을 때만 배포.
        
2. **Handler**
    
    - 특정 작업이 실행된 후에만 동작하는 후속 작업.
        
    - 예: `app.py`가 새로 배포되면 Flask 서비스를 재시작.
        

---

### 아키텍처 개요

```
[Ansible Control Node]
 ├── templates/app.py.j2  (템플릿)
 ├── site.yml             (Playbook)
 └── roles/web/handlers/main.yml (재시작 핸들러)
        ↓
[EC2: Flask App]
 ├── app.py (템플릿에서 생성됨)
 └── Flask 서비스 (핸들러가 필요 시 재시작)
```

---

### 코드 예시

#### 1. Template 파일 (`templates/app.py.j2`)

```python
from flask import Flask
import mysql.connector

app = Flask(__name__)

@app.route("/")
def hello():
    return "Hello from {{ env }} environment! Connected to DB: {{ db_host }}"

if __name__ == "__main__":
    app.run(host="0.0.0.0", port={{ app_port }})
```

- `{{ env }}`, `{{ db_host }}`, `{{ app_port }}` 같은 변수는 Playbook에서 전달된다.
    
- 예: dev 환경이면 `"Hello from dev environment!"`로 동작.
    

---

#### 2. Playbook (`flask-template.yml`)

```yaml
- name: Deploy Flask app with Template
  hosts: web
  become: true
  vars:
    env: dev
    db_host: terraform-mysql.abc123.ap-northeast-2.rds.amazonaws.com
    app_port: 5000

  tasks:
    - name: Install Flask
      apt:
        name: python3-flask
        state: present
        update_cache: yes

    - name: Deploy Flask app from template
      template:
        src: templates/app.py.j2
        dest: /home/ubuntu/flask-app/app.py
        owner: ubuntu
        group: ubuntu
        mode: '0644'
      notify: Restart Flask
```

- `template` 모듈은 `app.py.j2` 템플릿을 읽고 변수 값을 채워 넣어 실제 파일(`app.py`)을 만든다.
    
- `notify: Restart Flask` → 파일이 변경된 경우에만 핸들러를 호출한다.
    

---

#### 3. Handler 정의 (`roles/web/handlers/main.yml`)

```yaml
- name: Restart Flask
  shell: |
    pkill -f "python3 /home/ubuntu/flask-app/app.py" || true
    nohup python3 /home/ubuntu/flask-app/app.py > /home/ubuntu/flask-app/flask.log 2>&1 &
```

- 기존 Flask 프로세스를 종료한 뒤 새로 실행.
    
- 파일이 변경되지 않았다면 실행되지 않는다.
    

---

### 실습 절차

1. `templates/app.py.j2` 작성
    
    ```bash
    mkdir -p templates
    nano templates/app.py.j2
    ```
    
2. Playbook 실행
    
    ```bash
    ansible-playbook -i inventory.ini flask-template.yml
    ```
    
3. EC2 접속 후 확인
    
    - `/home/ubuntu/flask-app/app.py` 파일에 변수가 올바르게 치환되었는지 확인.
        
    - 브라우저에서 `http://<EC2_PUBLIC_IP>:5000` 접속 → “Hello from dev environment!” 확인.
        
4. 변수 변경 후 다시 실행
    
    ```yaml
    vars:
      env: prod
      app_port: 5001
    ```
    
    - 다시 Playbook 실행 → Flask 앱이 5001 포트에서 실행됨.
        

---

### 문제 해결

- **템플릿 변수 미치환 (`{{ var }}` 그대로 보임)**  
    → Playbook에 변수가 정의되지 않았거나 오타가 있음.
    
- **Handler 실행 안 됨**  
    → `notify` 키워드가 누락되었거나 파일에 변경 사항이 없을 경우.
    
- **Flask가 두 개 실행됨**  
    → 핸들러에서 기존 프로세스를 종료하지 않았을 가능성. `pkill` 명령 확인 필요.
    

---

### 학습 정리

- **템플릿(Jinja2)**: 변수 기반으로 유연한 설정 파일 생성 가능.
    
- **핸들러(Handler)**: 특정 작업이 변경될 때만 실행되는 후속 동작.
    
- 이 조합으로 환경별 설정 차이를 최소화하고, 효율적인 배포 자동화를 구현할 수 있다.
    

---

### 연습 문제

1. `templates/app.py.j2`에 `{{ db_user }}`, `{{ db_name }}` 변수를 추가하고 Playbook에서 해당 값을 주입해보라.
    
2. Flask 포트를 `5000`에서 `8080`으로 변경하고, 보안 그룹도 수정해 웹 접속이 가능한지 확인하라.
    
3. 핸들러를 수정해 Flask 실행 대신 `systemctl restart flask` 서비스를 관리하는 방식으로 바꿔보라.
    


---

# 7. Ansible 확장

## 7.2 Flask + DB 자동 배포

### 왜 Flask와 DB를 함께 배포해야 하는가

앞 절(7.1)에서는 Flask 앱을 템플릿으로 배포하고, 변경 시 핸들러로 재시작하는 구조를 만들었다. 하지만 웹 애플리케이션은 단순히 “Hello World”만 반환하지 않는다. 실제 서비스에서는 반드시 **데이터베이스**가 필요하다.

- 회원가입/로그인 같은 사용자 정보 저장
    
- 게시글, 상품, 로그 데이터 등 영구적 데이터 관리
    
- 여러 서버가 동시에 데이터를 공유
    

따라서 이번 실습에서는 Ansible이 **Flask 앱과 RDS(MySQL)**을 연결해 완전한 웹 애플리케이션 구조를 만드는 것을 목표로 한다.

---

### 아키텍처 개요

```
[로컬 Ansible 제어 노드]
   └── Playbook 실행
        ↓ SSH
[EC2 (Flask App, Public Subnet)]
   ├── Flask 설치 및 배포
   ├── RDS 접속 설정(app.py에 주입)
   └── Flask 서비스 실행 (5000)
        ↓
[RDS MySQL (Private Subnet)]
   └── 보안 그룹: EC2 SG에서만 3306 허용
```

- EC2에서 실행되는 Flask 앱이 RDS에 접속해 데이터를 조회/저장한다.
    
- RDS는 외부에 노출되지 않고, 오직 EC2만 접근 가능하다.
    
- Ansible이 템플릿과 핸들러를 통해 배포와 실행을 자동화한다.
    

---

### 코드 예시

#### 1. Template (`templates/app.py.j2`)

```python
from flask import Flask, request
import mysql.connector

app = Flask(__name__)

# DB 연결 설정
db = mysql.connector.connect(
    host="{{ db_host }}",
    user="{{ db_user }}",
    password="{{ db_password }}",
    database="{{ db_name }}"
)

@app.route("/")
def index():
    return "Hello from {{ env }}! Connected to DB: {{ db_host }}"

@app.route("/add", methods=["POST"])
def add():
    cursor = db.cursor()
    data = request.form.get("msg", "default message")
    cursor.execute("INSERT INTO messages (msg) VALUES (%s)", (data,))
    db.commit()
    return "Inserted: " + data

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

#### 2. Playbook (`flask-db.yml`)

```yaml
- name: Deploy Flask App with MySQL Connection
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
    - name: Install dependencies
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

    - name: Deploy Flask app with DB template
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
    `templates/app.py.j2`에 Flask + MySQL 연동 코드 작성.
    
2. **Playbook 실행**
    
    ```bash
    ansible-playbook -i inventory.ini flask-db.yml
    ```
    
3. **DB 준비**  
    EC2에서 RDS 접속 후 DB 및 테이블 생성:
    
    ```bash
    mysql -h terraform-mysql.abc123.ap-northeast-2.rds.amazonaws.com -u admin -p
    CREATE DATABASE testdb;
    USE testdb;
    CREATE TABLE messages (id INT AUTO_INCREMENT PRIMARY KEY, msg VARCHAR(255));
    ```
    
4. **애플리케이션 테스트**
    
    - 브라우저 접속: `http://<EC2_PUBLIC_IP>:5000/`
        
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

- **ModuleNotFoundError: No module named 'mysql.connector'**  
    → `mysql-connector-python`이 설치되지 않았을 때 발생. `pip3 install mysql-connector-python` 확인.
    
- **RDS Connection Timeout**  
    → RDS 보안 그룹에서 EC2 SG를 허용했는지 확인.
    
- **Flask 실행 안 됨**  
    → 핸들러(`Restart Flask`)가 실행되었는지 `ansible-playbook` 로그 확인.
    
- **POST 요청이 405 Method Not Allowed**  
    → Flask 라우트 `/add`에서 `methods=["POST"]` 확인.
    

---

### 학습 정리

- Ansible로 Flask 앱을 배포하면서, DB 연결까지 자동화할 수 있다.
    
- 템플릿(Jinja2)을 활용하면 환경별 DB 호스트, 사용자, 비밀번호를 유연하게 주입할 수 있다.
    
- 핸들러를 통해 앱이 변경될 때만 재시작하게 하여 효율적인 배포가 가능하다.
    
- 이제 인프라 자동화(EC2, RDS)와 애플리케이션 자동화(Flask, DB)가 완전히 연결되었다.
    

---

### 연습 문제

1. Playbook 변수를 수정해 `app_port=8080`으로 실행하고, 보안 그룹에서 8080 포트를 열어 확인하라.
    
2. DB 이름을 `prod_db`로 바꾸고 새 테이블을 만들어 애플리케이션이 올바르게 동작하는지 확인하라.
    
3. `/list` 라우트를 수정해 JSON 대신 HTML 테이블 형태로 결과를 반환하도록 템플릿을 변경해보라.
    


---

# 7. Ansible 확장

## 7.3 서비스 자동 재시작

### 왜 서비스 자동 재시작이 중요한가

실제 운영 환경에서는 단순히 코드를 복사하는 것만으로는 충분하지 않다.

- 애플리케이션 코드가 변경되면 반드시 **프로세스를 재시작**해야 한다.
    
- 설정 파일(예: DB 연결 정보)이 바뀌면 기존 프로세스는 이를 반영하지 못한다.
    
- 수동으로 `ssh` 접속해 `pkill` 후 다시 실행하는 방식은 비효율적이고, 사람의 실수 가능성도 크다.
    

Ansible은 이 문제를 **Handler**라는 기능으로 해결한다. Handler는 특정 작업이 변경되었을 때만 실행되는 후속 동작이다.  
예를 들어, Flask 앱 파일이 갱신되면 자동으로 서비스를 재시작하도록 설정할 수 있다.

---

### 아키텍처 개요

```
[Ansible Control Node]
   └── Playbook (템플릿 배포 시 notify)
        ↓
   └── Handler (Restart Flask)
        ↓
[EC2 Flask 서버]
   └── app.py 갱신 시 Flask 프로세스 자동 재시작
```

- Playbook의 `template` 작업이 변경 사항을 감지하면 `notify` 트리거 실행.
    
- Handler가 호출되어 기존 Flask 프로세스를 종료하고 새로 실행.
    
- 불필요한 재시작은 발생하지 않는다.
    

---

### 코드 예시

#### Playbook (`flask-restart.yml`)

```yaml
- name: Deploy Flask App with Auto Restart
  hosts: web
  become: true
  vars:
    app_port: 5000
    db_host: terraform-mysql.abc123.ap-northeast-2.rds.amazonaws.com
    db_user: admin
    db_password: password1234
    db_name: testdb

  tasks:
    - name: Deploy Flask app from template
      template:
        src: templates/app.py.j2
        dest: /home/ubuntu/flask-app/app.py
        owner: ubuntu
        group: ubuntu
        mode: '0644'
      notify: Restart Flask
```

- `template` 모듈이 파일을 업데이트하면 `notify: Restart Flask` 트리거 실행.
    
- 변경이 없으면 핸들러는 실행되지 않는다.
    

---

#### Handler (`roles/web/handlers/main.yml`)

```yaml
- name: Restart Flask
  shell: |
    pkill -f "python3 /home/ubuntu/flask-app/app.py" || true
    nohup python3 /home/ubuntu/flask-app/app.py > /home/ubuntu/flask-app/flask.log 2>&1 &
```

- 기존 Flask 프로세스를 종료(`pkill`).
    
- `nohup`으로 백그라운드 실행, 로그는 `flask.log`에 기록.
    
- 프로세스가 존재하지 않아도 오류 없이 통과(`|| true`).
    

---

#### 서비스 관리 확장 (systemd 활용)

운영 환경에서는 `systemctl`로 관리하는 것이 더 안전하다.

`/etc/systemd/system/flask.service` 파일을 Ansible로 배포:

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
```

Handler 수정:

```yaml
- name: Restart Flask Service
  systemd:
    name: flask
    state: restarted
    enabled: true
```

이제 Flask 앱은 서버 재부팅 후에도 자동 실행되며, 코드 변경 시 자동 재시작된다.

---

### 실습 절차

1. **템플릿 수정**  
    `templates/app.py.j2` 내용을 변경 (예: 메시지 출력 수정).
    
2. **Playbook 실행**
    
    ```bash
    ansible-playbook -i inventory.ini flask-restart.yml
    ```
    
3. **Handler 실행 확인**
    
    - `changed` 상태일 때만 `Restart Flask`가 실행되는지 로그 확인.
        
    - EC2에서 `ps aux | grep flask`로 새 프로세스 실행 여부 확인.
        
4. **브라우저 접속**
    
    - `http://<EC2_PUBLIC_IP>:5000` → 새로운 메시지가 반영되었는지 확인.
        

---

### 문제 해결

- **Handler 실행 안 됨**  
    → 템플릿에 실제 변경이 없으면 실행되지 않는다. 파일 내용을 일부 수정해 다시 실행.
    
- **Flask 두 개 실행**  
    → 기존 프로세스 종료가 실패했을 수 있다. `pkill` 대신 systemd 방식 권장.
    
- **서버 재부팅 시 Flask가 사라짐**  
    → `systemd` 서비스 등록을 하지 않았기 때문. `enabled: true`로 영구 실행 설정 필요.
    

---

### 학습 정리

- Handler는 **조건부 실행**을 가능하게 해, 불필요한 서비스 재시작을 막는다.
    
- Flask 같은 애플리케이션은 템플릿 배포 + Handler 재시작 조합으로 자동화한다.
    
- 운영 환경에서는 `systemd` 서비스로 관리해 **재부팅 후 자동 실행**까지 보장해야 한다.
    

---

### 연습 문제

1. Handler를 `Restart Nginx`로 바꾸고, Flask 앞단에 Nginx를 배포한 뒤 코드 변경 시 Nginx도 자동 재시작되도록 해보라.
    
2. systemd 서비스를 이용해 Flask를 `8080` 포트에서 실행하도록 수정하고 보안 그룹을 업데이트해 접속해보라.
    
3. Handler를 두 개 만들어, 코드 변경 시 `Restart Flask`, 설정 파일 변경 시 `Restart Nginx`가 각각 실행되도록 구분해보라.
    
