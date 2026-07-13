@echo off
for %%F in ("%~dp0*.ps1") do start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%%~fF"
