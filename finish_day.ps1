git add .
$summary = Read-Host "please input a summary for today's work (press Enter to use default)"
if (-not $summary) { $summary = "daily progress update $(Get-Date -Format 'yyyy-MM-dd')" }

git commit -m "feat: $summary"

Write-Host "--------------------------------------" -ForegroundColor Green
Write-Host "Saved successfully!" -ForegroundColor Green
Write-Host "check MATLAB window" -ForegroundColor Cyan