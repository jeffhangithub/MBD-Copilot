$currentBranch = git branch --show-current

if ($currentBranch -eq "main") {
    Write-Host "❌ 错误：你当前正在 main 分支！" -ForegroundColor Red
    exit
}

$confirm = Read-Host "⚠️ 准备销毁分支 $currentBranch 并丢失未保存更改？(y/n)"
if ($confirm -eq "y") {
    git checkout main
    git branch -D $currentBranch
    Write-Host "💥 [实验室已炸毁] 已安全撤回 main。" -ForegroundColor Yellow
}