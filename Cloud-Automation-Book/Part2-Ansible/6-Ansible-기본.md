
# 6. Ansible 기본

## 6.1 Inventory, Playbook, Role

### 왜 Ansible이 필요한가

앞 장까지 우리는 Terraform을 이용해 **서버, 네트워크, 데이터베이스 같은 인프라 자원**을 자동화했다. 그러나 서버가 만들어졌다고 해서 끝은 아니다.

- 서버 안에 소프트웨어를 설치해야 하고,
    
- 설정 파일을 배포해야 하며,
    
- 애플리케이션 코드를 올려야 한다.
    

이런 **서버 내부 구성 작업**을 자동화해주는 도구가 바로 **Ansible**이다.  
Ansible은 에이전트 설치가 필요 없고, **SSH 접속만 가능하다면 어디든지 작업을 실행**할 수 있다는 장점이 있다.

---

### Ansible의 3대 구성 요소

1. **Inventory**
    
    - 관리할 서버 목록을 정의하는 파일.
        
    - `[web]`, `[db]` 같은 그룹 단위로 묶을 수 있다.
        
2. **Playbook**
    
    - YAML 형식으로 작성된 실행 계획.
        
    - 어떤 서버에 어떤 작업을 수행할지 순서대로 정의한다.
        
3. **Role**
    
    - 재사용 가능한 작업 단위.
        
    - 디렉토리 구조로 역할을 나누어 관리 (예: `nginx 설치`, `flask 배포`).
        

---

### 아키텍처 개념

```
[로컬 제어 노드]
   └── Inventory (서버 목록)
   └── Playbook (작업 정의)
   └── Roles (작업 모듈화)
        ↓ SSH
[관리 대상 서버(EC2)]
   ├── 웹 서버 그룹
   └── DB 서버 그룹
```

- Ansible은 제어 노드(내 PC, 혹은 관리용 EC2)에서 실행된다.
    
- 대상 서버는 단순히 SSH와 Python만 있으면 된다.
    

---

### 코드 예시

#### 1. Inventory 파일 (`inventory.ini`)

```ini
[web]
ec2-13-125-12-34.ap-northeast-2.compute.amazonaws.com ansible_user=ubuntu ansible_ssh_private_key_file=./terraform-key.pem

[db]
ec2-15-164-78-90.ap-northeast-2.compute.amazonaws.com ansible_user=ubuntu ansible_ssh_private_key_file=./terraform-key.pem
```

- `[web]`, `[db]` 그룹으로 서버를 구분했다.
    
- `ansible_user`와 `ansible_ssh_private_key_file`로 접속 계정을 지정.
    

---

#### 2. Playbook 파일 (`site.yml`)

```yaml
- name: Configure web and db servers
  hosts: all
  become: true
  tasks:
    - name: Update apt repository
      apt:
        update_cache: yes

    - name: Install basic packages
      apt:
        name: [git, curl]
        state: present
```

- `hosts: all` → Inventory에 정의된 모든 서버에 적용.
    
- `tasks`는 순차적으로 실행된다.
    
- 여기서는 apt 업데이트와 기본 패키지 설치만 수행한다.
    

---

#### 3. Role 구조 예시

Ansible은 프로젝트를 Role 단위로 관리하는 것이 권장된다.

```
ansible/
 ├── inventory.ini
 ├── site.yml
 └── roles/
     └── web/
         ├── tasks/main.yml
         ├── templates/
         └── handlers/
```

예를 들어 `roles/web/tasks/main.yml` 파일에 웹 서버 설치 작업을 정의할 수 있다.

```yaml
# roles/web/tasks/main.yml
- name: Install nginx
  apt:
    name: nginx
    state: present

- name: Start nginx
  service:
    name: nginx
    state: started
    enabled: true
```

---

### 실습 절차

1. Ansible 설치
    
    ```bash
    sudo apt update
    sudo apt install ansible -y
    ansible --version
    ```
    
2. Inventory 작성 (`inventory.ini`)  
    EC2 퍼블릭 DNS를 넣고, 키 파일 경로 지정.
    
3. Playbook 작성 (`site.yml`)
    
4. Playbook 실행
    
    ```bash
    ansible-playbook -i inventory.ini site.yml
    ```
    
5. 실행 결과 확인
    
    - 각 서버에서 `git`, `curl`이 설치되었는지 확인.
        
    - `roles/web`을 추가했다면 `nginx` 실행 여부 확인.
        

---

### 문제 해결

- **Permission denied (publickey)**  
    → SSH 키 경로와 권한 확인 (`chmod 400 terraform-key.pem`).
    
- **Python not found**  
    → 대상 EC2에 Python이 없을 경우, 수동으로 `sudo apt install python3 -y` 실행.
    
- **Unreachable!**  
    → Security Group에서 Ansible 제어 노드 IP에 대해 22번 포트가 열려 있는지 확인.
    

---

### 학습 정리

- **Inventory**: 관리할 서버의 주소와 그룹 정의.
    
- **Playbook**: 실행할 작업을 YAML로 기술.
    
- **Role**: 작업을 구조화하고 재사용 가능하게 만드는 단위.
    
- Ansible은 SSH만 있으면 되므로 운영 환경에 빠르게 적용 가능.
    

---

### 연습 문제

1. Inventory 파일을 수정해 `[web]`과 `[db]` 그룹에 각각 다른 패키지를 설치하도록 Playbook을 분리해보라.
    
2. Role을 만들어 `roles/db/tasks/main.yml`에서 MySQL 클라이언트를 설치하도록 구성해보라.
    
3. `ansible all -i inventory.ini -m ping` 명령을 실행해 모든 서버 연결 상태를 확인해보라.
    


---

# 6. Ansible 기본

## 6.2 첫 번째 Flask 자동화 실습

### 왜 Flask인가?

Terraform으로 EC2와 RDS 같은 인프라를 만들었고, Ansible의 기본 구성 요소도 배웠다. 이제는 그 위에 실제 애플리케이션을 배포할 차례다.  
Flask는 파이썬 기반의 초경량 웹 프레임워크로, 배우기 쉽고 몇 줄의 코드만으로도 웹 서버를 띄울 수 있다. 그래서 **첫 번째 자동화 배포 실습**에 가장 적합하다.

이번 실습의 목표는 단순하다.

- Ansible로 EC2에 Flask를 설치하고,
    
- 간단한 웹 서버를 자동으로 실행시키는 것.
    

---

### 아키텍처 개요

```
[로컬 제어 노드]
   └── Ansible Playbook 실행
        ↓ SSH
[EC2: Public Subnet]
   └── Python3 + Flask 설치
   └── app.py 배포
   └── Flask 서버 실행 (포트 5000)
```

- 제어 노드(교수님 PC나 관리용 EC2)에서 Ansible 실행.
    
- EC2에 Flask 설치, 앱 배포, 실행까지 자동화.
    
- 웹 브라우저에서 `http://<EC2_PUBLIC_IP>:5000` 접속 → Flask 앱 응답 확인.
    

---

### 코드 예시

#### Inventory (`inventory.ini`)

```ini
[web]
ec2-13-125-12-34.ap-northeast-2.compute.amazonaws.com ansible_user=ubuntu ansible_ssh_private_key_file=./terraform-key.pem
```

---

#### Playbook (`flask.yml`)

```yaml
- name: Setup Flask Web App
  hosts: web
  become: true
  tasks:
    - name: Install Python3 and pip
      apt:
        name: [python3, python3-pip]
        state: present
        update_cache: yes

    - name: Install Flask
      pip:
        name: flask

    - name: Create app directory
      file:
        path: /home/ubuntu/flask-app
        state: directory
        owner: ubuntu
        group: ubuntu

    - name: Deploy Flask app
      copy:
        dest: /home/ubuntu/flask-app/app.py
        content: |
          from flask import Flask
          app = Flask(__name__)

          @app.route("/")
          def hello():
              return "Hello, Ansible Flask!"

          if __name__ == "__main__":
              app.run(host="0.0.0.0", port=5000)

    - name: Run Flask app
      shell: nohup python3 /home/ubuntu/flask-app/app.py > flask.log 2>&1 &
```

---

### 코드 해설

1. **Python3 + pip 설치**: EC2 기본 이미지에 Python이 없을 수 있으므로 명시적으로 설치.
    
2. **Flask 설치**: pip를 통해 Flask 프레임워크 설치.
    
3. **앱 디렉토리 생성**: `/home/ubuntu/flask-app` 폴더를 만든다.
    
4. **app.py 배포**: 간단한 Flask 앱을 EC2에 복사.
    
5. **Flask 실행**: 백그라운드에서 앱을 실행하고 로그를 `flask.log`에 기록.
    

---

### 실습 절차

1. Ansible 디렉토리 준비
    
    ```bash
    mkdir ansible-flask && cd ansible-flask
    nano inventory.ini
    nano flask.yml
    ```
    
2. Flask Playbook 실행
    
    ```bash
    ansible-playbook -i inventory.ini flask.yml
    ```
    
3. 실행 후 확인
    
    - EC2에 SSH 접속
        
    - `ps aux | grep flask`로 프로세스 확인
        
    - 브라우저에서 `http://<EC2_PUBLIC_IP>:5000` 접속 → “Hello, Ansible Flask!” 출력
        

---

### 문제 해결

- **ModuleNotFoundError: No module named 'flask'**  
    → pip 설치 실패 → `pip3 install flask` 수동 설치 후 Playbook 재실행.
    
- **Permission denied (publickey)**  
    → Inventory에서 키 경로와 사용자 계정(ubuntu) 확인.
    
- **브라우저 접속 불가**  
    → EC2 Security Group에서 5000 포트 열려 있는지 확인.  
    → `aws_security_group.web_sg`에 5000 포트 인바운드 추가 필요.
    

---

### 학습 정리

- Ansible은 서버 내부 애플리케이션 설치·배포를 자동화할 수 있다.
    
- Flask는 가볍고 빠르게 배포 실습을 하기 좋은 웹 프레임워크다.
    
- Inventory → Playbook → 실행 흐름을 경험하면서 Ansible의 구조를 이해할 수 있다.
    
- 보안 그룹 설정까지 고려해야 외부 접속이 가능하다.
    

---

### 연습 문제

1. Flask 앱의 응답 메시지를 `"Hello, DevOps!"`로 수정하고, Playbook을 다시 실행해 자동 배포되는지 확인하라.
    
2. Flask 서버를 `5001` 포트에서 실행하도록 Playbook을 수정하고, 보안 그룹을 업데이트해 접속해보라.
    
3. Role 구조(`roles/web/tasks/main.yml`)로 Playbook을 분리해, Flask 설치와 앱 배포를 역할 단위로 관리해보라.
    
