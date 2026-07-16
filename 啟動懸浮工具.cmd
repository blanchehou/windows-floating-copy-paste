@echo off
for %%F in ("%~dp0*.vbs") do start "" wscript.exe "%%~fF"
