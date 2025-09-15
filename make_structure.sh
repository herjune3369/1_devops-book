#!/bin/bash
# Cloud-Automation-Book 디렉토리 자동 생성 스크립트

mkdir -p Cloud-Automation-Book/{Part1-Terraform,Part2-Ansible,Part3-CICD,Part4-심화확장}

# Part1
touch Cloud-Automation-Book/Part1-Terraform/{1-Terraform-기본개념.md,2-네트워크-자동화.md,3-데이터베이스-자동화.md,4-로드밸런서-자동화.md,5-MiniProjectI-웹앱배포.md}

# Part2
touch Cloud-Automation-Book/Part2-Ansible/{6-Ansible-기본.md,7-Ansible-확장.md,8-MiniProjectII-Ansible배포.md}

# Part3
touch Cloud-Automation-Book/Part3-CICD/{9-GitHubActions-기초.md,10-Terraform-Ansible-연동.md,11-Terraform-Output-전달.md,12-MiniProjectIII-CICD.md}

# Part4
touch Cloud-Automation-Book/Part4-심화확장/{13-Terraform-State관리.md,14-확장아이디어.md,15-부록.md}

# SUMMARY.md (GitBook 목차 파일)
cat <<EOT > Cloud-Automation-Book/SUMMARY.md
# Summary

## Part 1. Terraform 인프라 자동화
* [Terraform 기본 개념과 실습](Part1-Terraform/1-Terraform-기본개념.md)
* [네트워크 인프라 자동화](Part1-Terraform/2-네트워크-자동화.md)
* [데이터베이스 자동화](Part1-Terraform/3-데이터베이스-자동화.md)
* [로드밸런서 자동화](Part1-Terraform/4-로드밸런서-자동화.md)
* [Mini Project I – 웹앱 배포](Part1-Terraform/5-MiniProjectI-웹앱배포.md)

## Part 2. Ansible 자동화
* [Ansible 기본](Part2-Ansible/6-Ansible-기본.md)
* [Ansible 확장](Part2-Ansible/7-Ansible-확장.md)
* [Mini Project II – Ansible 배포 자동화](Part2-Ansible/8-MiniProjectII-Ansible배포.md)

## Part 3. GitHub Actions 기반 CI/CD
* [GitHub Actions 기초](Part3-CICD/9-GitHubActions-기초.md)
* [Terraform + Ansible 연동](Part3-CICD/10-Terraform-Ansible-연동.md)
* [Terraform Output 전달](Part3-CICD/11-Terraform-Output-전달.md)
* [Mini Project III – CI/CD 파이프라인 완성](Part3-CICD/12-MiniProjectIII-CICD.md)

## Part 4. 심화 및 확장
* [Terraform State 관리](Part4-심화확장/13-Terraform-State관리.md)
* [확장 아이디어](Part4-심화확장/14-확장아이디어.md)
* [부록](Part4-심화확장/15-부록.md)
EOT
