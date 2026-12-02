@echo off
chcp 65001 >nul
title 拖文件到图标上即可传到Linux
color 0A

set "RCLONE=E:\tools\rclone\rclone.exe"
set "CONF=E:\tools\rclone\rclone.conf"
set "DEST=school:backup_from_win/新传文件"

echo.
echo  ============================================
echo   把文件或文件夹拖到本窗口，回车即可上传
echo   目标: Linux /home/<你的Linux用户名>/backup_from_win/新传文件
echo  ============================================
echo.

if "%~1"=="" (
  echo  用法: 把要传的文件/文件夹拖到"拖到这里就传.bat"图标上
  echo.
  echo  或者直接双击后，在下面手动粘贴路径:
  set /p ITEM="  请输入要传的文件或文件夹完整路径: "
) else (
  set "ITEM=%~1"
)

if not exist "%ITEM%" (
  echo  [错误] 找不到: %ITEM%
  pause
  exit /b 1
)

echo.
echo  正在上传: %ITEM%
echo.
"%RCLONE%" --config "%CONF%" copy "%ITEM%" "%DEST%" --transfers 8 --checkers 16 --progress --stats 10s -v

echo.
if errorlevel 1 (
  echo  [失败] 传输出错，请看上面红色提示
) else (
  echo  [完成] 文件已上传到 Linux 的 backup_from_win/新传文件 目录
)
echo.
pause
