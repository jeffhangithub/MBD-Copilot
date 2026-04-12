# 切换到 main 并更新
git checkout main
git pull origin main

# 创建带日期的新分支
$branchName = "dev-$(Get-Date -Format 'yyyyMMdd-HHmm')"
git checkout -b $branchName

# 初始提交
git add .
git commit -m "chore: start dev session $branchName"

Write-Host "🚀 [实验室已开启] 当前分支: $branchName" -ForegroundColor Green