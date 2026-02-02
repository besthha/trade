# FlashEx Seckill System - Startup Script
$OutputEncoding = [System.Text.Encoding]::UTF8

function Write-Step {
    param([string]$msg)
    Write-Host "`n>>> $msg" -ForegroundColor Cyan
}

function Write-Error-And-Pause {
    param([string]$msg)
    Write-Host "`n[ERROR] $msg" -ForegroundColor Red
    Write-Host "Press any key to exit..."
    $null = [Console]::ReadKey($true)
    exit
}

try {
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "   FlashEx Distributed Seckill System" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan

    # 1. Check Java Version
    Write-Step "Checking Environment..."
    $javaVer = java -version 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error-And-Pause "Java not found. Please install JDK 17+."
    }
    Write-Host "Java is ready." -ForegroundColor Green

    $mavenVer = mvn -v 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error-And-Pause "Maven not found. Please install Maven."
    }
    Write-Host "Maven is ready." -ForegroundColor Green

    # 2. Port Cleanup (8080)
    Write-Step "Cleaning up Port 8080..."
    $port = 8080
    $process = Get-NetTCPConnection -LocalPort $port -ErrorAction SilentlyContinue | 
               Where-Object { $_.State -eq "Listen" } | 
               Select-Object -First 1
    
    if ($process) {
        $pidToKill = $process.OwningProcess
        Write-Host "Killing process $pidToKill on port $port..." -ForegroundColor Yellow
        Stop-Process -Id $pidToKill -Force -ErrorAction SilentlyContinue
    }
    Write-Host "Port 8080 is clear." -ForegroundColor Green

    # 3. Redis Check
    Write-Step "Checking Redis (localhost:6379)..."
    # 缩短超时时间，避免长时间等待
    $redisCheck = Test-NetConnection -ComputerName localhost -Port 6379 -InformationLevel Quiet -WarningAction SilentlyContinue
    if (-not $redisCheck) {
        Write-Host "INFO: Redis not detected, system will run in DB-Fallback mode." -ForegroundColor Green
        Write-Host "Functionality is fully supported, but performance may be lower than Redis mode." -ForegroundColor Gray
    } else {
        Write-Host "Redis is online (High Performance Mode)." -ForegroundColor Green
    }

    # 4. SQL Server Check
    Write-Step "Checking SQL Server (localhost:1433)..."
    $sqlCheck = Test-NetConnection -ComputerName localhost -Port 1433 -InformationLevel Quiet -WarningAction SilentlyContinue
    if (-not $sqlCheck) {
        Write-Host "WARNING: SQL Server not detected on port 1433!" -ForegroundColor Red
        Write-Host "Please ensure SQL Server is running and allows TCP/IP connections." -ForegroundColor Yellow
    } else {
        Write-Host "SQL Server is online." -ForegroundColor Green
    }

    # 4. Compile and Run
    Write-Step "Compiling and Starting Backend..."
    Write-Host "This may take a minute for the first time..." -ForegroundColor Gray
    
    # 使用 Start-Process 开启一个持久的后台窗口运行 Spring Boot
    # 显式切换到脚本所在目录，防止路径包含空格导致失败
    $bootCommand = "cd '$PSScriptRoot'; mvn spring-boot:run"
    Start-Process powershell -ArgumentList "-NoExit", "-Command", "$bootCommand"
    
    Write-Host "`nSystem is initializing..." -ForegroundColor Cyan
    for ($i=1; $i -le 10; $i++) {
        Write-Host "Waiting... ($i/10)"
        Start-Sleep -Seconds 2
    }

    # 5. Launch Frontend
    Write-Step "Opening Dashboard..."
    Start-Process "http://localhost:8080/"

    Write-Host "`n========================================" -ForegroundColor Cyan
    Write-Host "   FlashEx SYSTEM STARTING..." -ForegroundColor Cyan
    Write-Host "   Backend is running in a new window." -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    
} catch {
    Write-Error-And-Pause $_.Exception.Message
}

Write-Host "`nStartup script finished. Press any key to close this monitor window."
$null = [Console]::ReadKey($true)
