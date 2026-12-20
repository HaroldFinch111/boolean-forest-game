$ErrorActionPreference = 'Stop'

$usbipd = 'C:\Program Files\usbipd-win\usbipd.exe'
$distribution = 'Ubuntu'
$hwServer = '/opt/Xilinx/2025.2.1/Vivado/bin/hw_server'

if (-not (Test-Path -LiteralPath $usbipd)) {
    throw "找不到 usbipd-win，请先安装 usbipd-win。"
}

# Keep WSL 2 alive while Vivado uses the USB/JTAG device.
$wslKeepAlive = Start-Process -FilePath 'wsl.exe' -ArgumentList @('-d', $distribution, '--', 'bash', '-lc', 'sleep 2147483') -WindowStyle Hidden -PassThru
Start-Sleep -Seconds 2

$deviceList = & $usbipd list | Out-String
$deviceMatch = [regex]::Match($deviceList, '(?m)^(?<bus>\S+)\s+0403:6010\s+')
if (-not $deviceMatch.Success) {
    throw '未找到板卡 USB 设备 0403:6010。请检查 USB 数据线和板卡供电。'
}
$busId = $deviceMatch.Groups['bus'].Value
$devicePattern = '(?m)^' + [regex]::Escape($busId) + '\s+0403:6010'
$attachedPattern = $devicePattern + '\s+.*\sAttached\s*$'
if ($deviceList -notmatch $devicePattern) {
    throw "未找到板卡 USB 总线 $busId。请检查 USB 数据线和板卡供电。"
}

if ($deviceList -notmatch $attachedPattern) {
    & $usbipd attach --wsl --busid $busId
}

Start-Sleep -Seconds 3

# Start hw_server only when one is not already listening.
$hwCommand = "if ! pgrep -f '[u]nwrapped/.*/hw_server' >/dev/null; then nohup $hwServer -s TCP:127.0.0.1:3121 >/tmp/boolean_hw_server.log 2>&1 < /dev/null & fi"
wsl.exe -d $distribution -- bash -lc $hwCommand
Start-Sleep -Seconds 2

$finalList = & $usbipd list | Out-String
if ($finalList -notmatch $attachedPattern) {
    throw "USB 设备未附加到 WSL。请保持 Ubuntu 窗口运行后重试。"
}

$usb = wsl.exe -d $distribution -- bash -lc 'lsusb | grep -F 0403:6010'
if (-not $usb) {
    throw "WSL 内没有检测到 0403:6010，请重新插拔 USB 线后重试。"
}

Write-Host '板卡 JTAG 已连接到 WSL。' -ForegroundColor Green
Write-Host $usb
Write-Host '现在打开 Vivado Hardware Manager，选择 Open Target -> Auto Connect。'
Write-Host '保持本 PowerShell 窗口和 Vivado 运行期间的 WSL 实例，不要执行 wsl --shutdown。'

