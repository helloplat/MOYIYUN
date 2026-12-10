@echo off
set "SYS=%SystemRoot%\System32"
"%SYS%\chcp.com" 936 >nul
setlocal EnableDelayedExpansion
"%SYS%\mode.com" con: cols=80 lines=40 >nul
title 定时自动关机设置（B 版）
if not defined PREFIX set "PREFIX=AutoShutdown_"
set "LEGACY=AutoShutdownDaily"
set "STK=%SYS%\schtasks.exe"
set "FS=%SYS%\findstr.exe"

:MENU
cls
echo.
echo  ==================================================================
echo.
echo             W i n d o w s   定 时 自 动 关 机
echo                    (B 版)
echo.
echo  ==================================================================
echo.
call :LIST
echo.
echo  ------------------------------------------------------------------
echo.
echo     [1]   添加关机时间（可以添加多个）
echo     [2]   取消某一个关机计划
echo     [3]   取消全部关机计划
echo     [0]   退出
echo.
echo  ------------------------------------------------------------------
echo.
set "CH="
set /p "CH=    请输入编号后回车: "
if not defined CH goto MENU
if "%CH%"=="1" goto SET
if "%CH%"=="2" goto DELONE
if "%CH%"=="3" goto DELALL
if "%CH%"=="0" goto END
echo.
echo    输入无效，请重新输入...
goto MENU


rem ===== 列出所有关机计划，结果存入 CNT 和 TN[编号] =====
:LIST
set /a CNT=0
set "QF=%TEMP%\zdx_sd_list.txt"
"%STK%" /Query /FO CSV /NH 2>nul | "%FS%" /i /l /c:"\%PREFIX%" > "%QF%" 2>nul
for /f "usebackq tokens=1-2 delims=," %%a in ("%QF%") do (
    set /a CNT+=1
    set "TNAME=%%~a"
    set "TNEXT=%%~b"
    set "TN[!CNT!]=!TNAME!"
    echo       [!CNT!]  每天 !TNAME:~-4,2!:!TNAME:~-2!        下次：!TNEXT!
)
if exist "%QF%" del "%QF%" 2>nul
if !CNT! EQU 0 echo       还没有设置关机计划，电脑不会自动关机。
"%STK%" /Query /TN "%LEGACY%" >nul 2>nul
if not errorlevel 1 echo       注意：还有一个旧版计划 %LEGACY%，选 [3] 取消全部时可一并删除。
exit /b


:SET
cls
echo.
echo  ==================================================================
echo                添加关机时间
echo  ==================================================================
echo.
echo    请输入每天关机的时间，24 小时制，格式 时:分
echo.
echo     22:30    晚上 10 点 30 分关机
echo     09:38    早上 9 点 38 分关机
echo.
echo    中英文冒号都可以识别，直接输入即可。
echo    同一个时间重复添加会覆盖，不会出现两个。
echo    直接回车可返回上一级。
echo.
set "TS="
set /p "TS=    请输入关机时间: "
if not defined TS goto MENU

rem ===== 去掉所有空格 =====
set "TS=!TS: =!"

rem ===== 中文冒号 ： 转英文冒号 : =====
rem 中文冒号是 GBK 双字节，cmd 的 set 无法替换，借 PowerShell 处理。
rem 为避开 for /f 的引号问题，用临时文件传递：写入 -> 替换 -> 读回。
set "TMPF=%TEMP%\zdx_sd_ts.txt"
>"%TMPF%" echo !TS!
"%SYS%\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "$p=$env:TEMP+'\zdx_sd_ts.txt'; $s=[IO.File]::ReadAllText($p,[Text.Encoding]::GetEncoding(936)); $s=$s.Trim().Replace([char]0xFF1A,':'); [IO.File]::WriteAllText($p,$s,[Text.Encoding]::GetEncoding(936))"
set "TS2="
set /p "TS2="<"%TMPF%"
del "%TMPF%" >nul 2>nul
if defined TS2 set "TS=!TS2!"
rem ===== 非法字符拦截 =====
set "SN=!TS!"
set "SN=!SN:&=!"
set "SN=!SN:|=!"
set "SN=!SN:<=!"
set "SN=!SN:>=!"
set "SN=!SN:^=!"
if not "!SN!"=="!TS!" (
    echo.
    echo    [错误] 只能输入数字和冒号。
    echo.
    pause
    goto SET
)

rem ===== 格式校验：1-2 位小时 : 1-2 位分钟 =====
echo(!TS!|"%FS%" /r /c:"^[0-9][0-9]*:[0-9][0-9]*$" >nul
if errorlevel 1 (
    echo.
    echo    [错误] 格式不对。例如 22:30、09:38、07:05。
    echo.
    pause
    goto SET
)

for /f "tokens=1,2 delims=:" %%a in ("!TS!") do (
    set "HH=%%a"
    set "MM=%%b"
)

rem ===== 补零：用 for /l 数长度，09 不会被补成 009 =====
set "HLEN=0"
for /l %%i in (0,1,3) do if not "!HH:~%%i,1!"=="" set /a HLEN=%%i+1
set "MLEN=0"
for /l %%i in (0,1,3) do if not "!MM:~%%i,1!"=="" set /a MLEN=%%i+1
if !HLEN! GTR 2 (
    echo.
    echo    [错误] 小时最多两位，你输入的是 !HH!。
    echo.
    pause
    goto SET
)
if !MLEN! GTR 2 (
    echo.
    echo    [错误] 分钟最多两位，你输入的是 !MM!。
    echo.
    pause
    goto SET
)
if !HLEN! EQU 1 set "HH=0!HH!"
if !MLEN! EQU 1 set "MM=0!MM!"

rem ===== 范围校验 =====
set /a HVAL=1!HH!-100
set /a MVAL=1!MM!-100
if !HVAL! GEQ 24 (
    echo.
    echo    [错误] 小时只能是 0 到 23，你输入的是 !HH!。
    echo.
    pause
    goto SET
)
if !MVAL! GEQ 60 (
    echo.
    echo    [错误] 分钟只能是 0 到 59，你输入的是 !MM!。
    echo.
    pause
    goto SET
)


set "TSTR=!HH!:!MM!"
set "TNAME=%PREFIX%!HH!!MM!"
echo.
echo    正在创建计划任务...
"%STK%" /Create /TN "!TNAME!" /TR "shutdown.exe /s /t 15 /f /c 按计划将在15秒后关机" /SC DAILY /ST !TSTR! /F >nul 2>nul
rem ===== 回查：任务确实存在才算成功 =====
"%STK%" /Query /TN "!TNAME!" >nul 2>nul
if errorlevel 1 (
    echo.
    echo    [失败] 创建计划任务失败。
    echo    可以右键本文件，选择「以管理员身份运行」再试一次。
    echo.
    pause
    goto MENU
)

echo.
echo    [成功] 已添加：每天 !TSTR! 自动关机。
echo.
echo    到点后系统会先弹出提示：按计划将在 15 秒后关机。
echo    这 15 秒内打开命令提示符，输入  shutdown /a
echo    就能取消这一次关机。
echo.
pause
goto MENU


:DELONE
cls
echo.
echo  ==================================================================
echo                取消某一个关机计划
echo  ==================================================================
echo.
call :LIST
echo.
if !CNT! EQU 0 (
    echo.
    pause
    goto MENU
)
echo.
set "IDX="
set /p "IDX=    请输入要取消的编号（直接回车返回）: "
if not defined IDX goto MENU
echo(!IDX!|"%FS%" /r /c:"^[1-9][0-9]*$" >nul
if errorlevel 1 goto DELONE_BAD
if !IDX! GTR !CNT! goto DELONE_BAD
set "TARGET=!TN[%IDX%]!"
echo.
"%STK%" /Delete /TN "!TARGET!" /F >nul 2>nul
if errorlevel 1 (
    echo    [失败] 取消失败，请右键本文件「以管理员身份运行」再试。
) else (
    echo    [成功] 已取消：每天 !TARGET:~-4,2!:!TARGET:~-2! 的关机计划。
)
echo.
pause
goto MENU

:DELONE_BAD
echo.
echo    [错误] 请输入 1 到 !CNT! 之间的编号。
echo.
pause
goto DELONE


:DELALL
cls
echo.
echo  ==================================================================
echo                取消全部关机计划
echo  ==================================================================
echo.
call :LIST
echo.
set "HASOLD="
"%STK%" /Query /TN "%LEGACY%" >nul 2>nul
if not errorlevel 1 set "HASOLD=1"
if !CNT! EQU 0 if not defined HASOLD (
    echo    本来就没有关机计划，不需要取消。
    echo.
    pause
    goto MENU
)
set "YN="
set /p "YN=    确定取消上面全部关机计划吗? 输入 Y 确认，直接回车返回: "
if /i not "!YN!"=="Y" goto MENU
set /a FAILED=0
for /l %%i in (1,1,!CNT!) do (
    "%STK%" /Delete /TN "!TN[%%i]!" /F >nul 2>nul
    if errorlevel 1 set /a FAILED+=1
)
if defined HASOLD "%STK%" /Delete /TN "%LEGACY%" /F >nul 2>nul
echo.
if !FAILED! EQU 0 (
    echo    [成功] 已取消全部关机计划，电脑不会再自动关机了。
) else (
    echo    [注意] 有 !FAILED! 个计划取消失败，请右键本文件
    echo           「以管理员身份运行」再试一次。
)
echo.
pause
goto MENU


:END
endlocal
exit /b
