# חיבור schwarzbaum.co.il ו-www לאתר ב-Static Web Apps, עם תעודת HTTPS חינמית ש-Azure מחדשת לבד.
# גרסת PowerShell של azure-domain.sh. מריצים אחרי azure-create.ps1, באותו מנוי:  .\deploy\azure-domain.ps1
# הסקריפט מדפיס את רשומות ה-DNS שצריך להוסיף ומחכה לאישור. עד שה-DNS מתעדכן, האתר הישן ממשיך לעבוד.
$ErrorActionPreference = 'Stop'

$RG     = if ($env:RG)     { $env:RG }     else { 'rg-schwarzbaum' }
$Name   = if ($env:NAME)   { $env:NAME }   else { 'schwarzbaum-site' }
$Domain = if ($env:DOMAIN) { $env:DOMAIN } else { 'schwarzbaum.co.il' }

function Check($what) { if ($LASTEXITCODE -ne 0) { throw "נכשל: $what" } }

$HostName = az staticwebapp show -n $Name -g $RG --query defaultHostname -o tsv; Check 'קריאת האתר (האם המנוי הנכון? az account show)'

# 1. הדומיין הראשי (בלי www): אימות בעלות ברשומת TXT. --no-wait כי האימות עצמו מחכה ל-DNS.
az staticwebapp hostname set -n $Name -g $RG --hostname $Domain --validation-method dns-txt-token --no-wait -o none
Check 'בקשת חיבור הדומיין'
Write-Host 'ממתין לקוד האימות...'
$Token = ''
# בזמן ההמתנה show עלול לענות "לא נמצא". ב-Windows PowerShell הפניית stderr הופכת את זה לשגיאה שעוצרת, לכן Continue כאן.
$ErrorActionPreference = 'Continue'
for ($i = 0; $i -lt 30 -and -not $Token; $i++) {
  Start-Sleep -Seconds 10
  # בלי סוגריים ומרכאות בשאילתה: az ב-Windows עובר דרך cmd, שמפרק אותם.
  $Token = az staticwebapp hostname show -n $Name -g $RG --hostname $Domain --query validationToken -o tsv 2>$null
}
$ErrorActionPreference = 'Stop'
if (-not $Token) { throw 'לא התקבל קוד אימות. להריץ שוב בעוד כמה דקות.' }

Write-Host @"

להוסיף ב-DNS של $Domain (ולמחוק את רשומות ה-A הקיימות של @ ושל www, שמפנות היום לשרת הישן):

  TXT    @     $Token
  CNAME  www   $HostName
  @ (השורש): ALIAS / ANAME / CNAME flattening אל $HostName
     אם ספק ה-DNS לא תומך בזה לשורש: להשאיר את @ כמו שהוא, להפנות רק את www,
     ובשורש להגדיר הפניה ל-https://www.$Domain

לא לגעת ברשומות MX ו-TXT של המייל.
"@
Read-Host 'הוספת את הרשומות? (Enter להמשך)' | Out-Null

# 2. www: האימות הוא ה-CNAME עצמו. אם ה-DNS עוד לא התעדכן - זה נכשל, ובטוח להריץ שוב.
$ErrorActionPreference = 'Continue'
az staticwebapp hostname set -n $Name -g $RG --hostname "www.$Domain" -o none
$ErrorActionPreference = 'Stop'
if ($LASTEXITCODE -ne 0) { Write-Host "www עוד לא אומת (ה-DNS לא התעדכן). להריץ שוב מאוחר יותר; זה בטוח." }

az staticwebapp hostname list -n $Name -g $RG -o table
Write-Host "RESULT=OK  כשהסטטוס Ready - האתר ב-https://$Domain מוגש מ-Azure, עם תעודה."
