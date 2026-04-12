git add .
$summary = Read-Host "please input a summary for today's work (press Enter to use default)"
if (-not $summary) { $summary = "daily progress update $(Get-Date -Format 'yyyy-MM-dd')" }

git commit -m "feat: $summary"

git push origin agent-safety-setup/20260411

git status