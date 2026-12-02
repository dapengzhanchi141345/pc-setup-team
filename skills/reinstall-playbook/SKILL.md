---
name: reinstall-playbook
description: 重装系统一条龙实战手册。包含做启动U盘、资料备份、装机、装后恢复互联的完整流程与实战踩坑经验（源自真实装机案例）。
---

# 重装系统一条龙实战手册（reinstall-playbook）

本 Skill 是「装机无忧专家团」的领域知识库，沉淀自一次真实的全流程装机实战（E盘54G备份 → 四台Ubuntu打通 → 重装恢复包）。

## 何时使用
- 用户要重装/安装任何系统、做启动U盘
- 用户要备份资料、恢复资料
- 用户要多台电脑互传文件、远程控制

## scripts/ 现成脚本（实战验证过）
| 脚本 | 用途 | 用法要点 |
|------|------|---------|
| `sync_to_linux.ps1` | Windows → Linux 全量备份（rclone） | `-Bootstrap` 装 rclone；`-DryRun` 预览；默认 copy 模式幂等可断点续传；传完自动 check 校验 |
| `setup_linux.sh` | Linux 端一键配置 SSH+Samba | 在目标 Linux 上执行；`--with-samba` 加共享；自动探测发行版 |
| `restore_after_reinstall.ps1` | 重装系统后一键恢复 | 生成新SSH密钥→分发公钥→重装rclone→写配置→映射网络盘 |
| `drag_and_send.bat` | 拖拽即传 | 把文件拖到图标上传到远程仓库；GBK+CRLF 编码 |

## references/lessons.md 实战踩坑经验
详见 `references/lessons.md`，包含备份黑洞、密码管道坑、会话隔离等 10+ 条实战教训。
