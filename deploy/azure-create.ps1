# הקמה חד-פעמית של האתר ב-Azure Static Web Apps (תוכנית Free) - גרסת PowerShell של azure-create.sh.
# מריצים מתיקיית הריפו, אחרי az login ו-gh auth login:  .\deploy\azure-create.ps1
# ה-token לא מודפס: הוא עובר ישר לסוד של GitHub, כדי שלא יישאר בטרמינל או בקובץ.
$ErrorActionPreference = 'Stop'

$RG       = if ($env:RG)       { $env:RG }       else { 'rg-schwarzbaum' }
$Name     = if ($env:NAME)     { $env:NAME }     else { 'schwarzbaum-site' }
# Static Web Apps לא זמין באזור ישראל; התוכן מוגש בכל מקרה מרשת עולמית, האזור קובע רק איפה נשמרות ההגדרות.
$Location = if ($env:LOCATION) { $env:LOCATION } else { 'westeurope' }
$Repo     = if ($env:REPO)     { $env:REPO }     else { 'DavidES2026/Website_meta' }

foreach ($cmd in 'az', 'gh') {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { throw "חסר $cmd" }
}
# פקודות חיצוניות לא עוצרות את הסקריפט כשהן נכשלות, ולכן בודקים כל אחת.
function Check($what) { if ($LASTEXITCODE -ne 0) { throw "נכשל: $what" } }

Write-Host ("מנוי: " + (az account show --query name -o tsv)); Check 'az account show (צריך az login)'

az group create -n $RG -l $Location -o none; Check 'יצירת קבוצת משאבים'
# בודקים קיום דרך list ולא show: ב-Windows PowerShell הודעת "לא נמצא" של show נחשבת שגיאה ועוצרת את הסקריפט.
# בלי סוגריים ומרכאות בשאילתה: az ב-Windows עובר דרך cmd, שמפרק אותם ("-o was unexpected").
$existing = @(az staticwebapp list -g $RG --query '[].name' -o tsv); Check 'בדיקת קיום האתר'
if ($existing -notcontains $Name) {
  az staticwebapp create -n $Name -g $RG -l $Location --sku Free -o none; Check 'יצירת האתר'
}

az staticwebapp secrets list -n $Name -g $RG --query properties.apiKey -o tsv |
  gh secret set AZURE_STATIC_WEB_APPS_API_TOKEN -R $Repo
Check 'שמירת המפתח ב-GitHub (צריך gh auth login)'

$HostName = az staticwebapp show -n $Name -g $RG --query defaultHostname -o tsv; Check 'קריאת כתובת האתר'
# מעלים מהענף הנוכחי, כדי לבדוק בכתובת הזמנית עוד לפני המיזוג. הדומיין עדיין מפנה לשרת הישן.
$Branch = git branch --show-current
if (-not $Branch) { $Branch = 'main' }
gh workflow run deploy.yml -R $Repo --ref $Branch

Write-Host ''
Write-Host "RESULT=OK  האתר יעלה בעוד כדקה בכתובת: https://$HostName"
