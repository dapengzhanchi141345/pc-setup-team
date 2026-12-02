# 实战踩坑经验（lessons.md）

源自 2026-12-02 真实装机实战：Windows E盘 54G / 52.2万文件全量备份至 Ubuntu 仓库 + 四台 Linux 打通 + 重装一键恢复包。每条都是真金白银换来的教训。

## 一、备份传输类

1. **海量小文件黑洞必须先排除**：应用缓存（.workbuddy 会话缓存、Electron 的 Code Cache/GPUCache）、venv、node_modules、pnpm store、__pycache__ 这类目录动辄几十万个小文件，传输永不收敛。扫描一个缓存目录 2 分钟都跑不完。**先加 --exclude 再传**。
2. **失控递归备份目录**：某备份脚本把 backup 目录嵌套复制进自身上百层（backup/snapshots/2026-xx-xx/backup/snapshots/...），是整盘扫描超时的元凶。发现路径深度异常立即排查，精确截断该链（不要用太宽泛的 exclude 误伤正常资料）。
3. **rclone copy 幂等可中断重启**：传输中断后原命令重跑即可，已传文件自动跳过。大任务分多轮"发现垃圾→止损→补规则→重启"是完全可行的策略。
4. **rclone 错误被管道吞掉**：`rclone copy ... | tail -2` 会吞掉报错，上传后必须用 `rclone lsl` 复核。
5. **.partial 等运行时临时文件校验必不匹配**：源文件在传输时仍被程序写入，MD5 必然不同，属正常现象，甄别后不算失败。
6. **全盘统计容易超时**：小文件太多的盘用 du/rclone size 全量统计会卡死。改用「远程落盘目录分布」反推进度更快。
7. **保持原目录结构备份**：原样备份让用户找回文件不用重新记路径，本身就是最好的分类。

## 二、Linux 接入类

8. **smbpasswd 不吃管道密码**：`printf 'pw\npw\n' | sudo smbpasswd -a user` 会失败。正解：先 `echo pw | sudo -S -v` 缓存 sudo 凭证，再 `printf 'pw\npw\n' | sudo smbpasswd -s -a user`。
9. **net use 会话隔离**：在后台/SSH 会话里 `net use` 映射的盘符，用户交互桌面看不到。跨会话文件传输用 rclone/SSH 免密，别依赖映射盘。
10. **SSH_ASKPASS 非交互密码登录**：`DISPLAY=dummy SSH_ASKPASS=脚本 SSH_ASKPASS_REQUIRE=force ssh -o PreferredAuthentications=password` 可脚本化密码登录；临时 askpass 文件含明文密码，**用完必须立刻删除**。
11. **sudo -n 会误判权限**：`sudo -n true` 会把"有 sudo 但需输密码"误判为无权限。判断权限应检测 sudo 命令存在并允许交互。
12. **远程拉起图形窗口**：从 gnome-shell 进程的 /proc/PID/environ 提取 DISPLAY/XAUTHORITY/XDG_RUNTIME_DIR/DBUS_SESSION_BUS_ADDRESS，export 后可远程弹 nautilus 窗口。
13. **校园网 AP 隔离**：局域网 ping 不通/端口不通的常见元凶是路由器 AP/客户端隔离，先查它再查防火墙。

## 三、脚本编码类

14. **中文 bat 必须 GBK + CRLF**，ps1 用 UTF-8 BOM，否则 cmd/PowerShell 乱码或命令粘连。
15. **Write 工具写出的中文 bat 实际落盘是 GBK**，读取转换时按 GBK 处理。
16. **clip.exe 跨 Git Bash 写系统剪贴板最稳**：`clip.exe < file`，比 PowerShell Set-Clipboard 可靠。

## 四、流程设计类

17. **第一步不得依赖未建立的通道**：给用户的跨机器流程，第一步若要求"在对面机器跑某脚本"，而通道还没建好，就是鸡生蛋死局。先做通道（哪怕U盘人肉传），再走自动流程。
18. **备份未校验通过前，不得格盘**：装机师动手的硬前置条件。
19. **先 DryRun 预览再真传**，但预览也可能卡在扫描阶段——预览超时不等于失败，看日志确认后可直接真传。
20. **C 盘铁律**：工具（rclone 等）装到 D/E 盘；临时目录显式指向非 C 盘。
