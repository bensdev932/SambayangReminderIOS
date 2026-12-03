@echo off
setlocal
wsl env "PATH=/home/ben/.local/share/swiftly/bin:/usr/local/bin:/usr/bin:/bin" "USBMUXD_SOCKET_ADDRESS=127.0.0.1:27015" bash -c "cd /mnt/c/Users/ben/SambayangReminderIOS && xtool %*"
endlocal
