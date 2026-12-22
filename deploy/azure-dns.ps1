# העברת ה-DNS של schwarzbaum.co.il ל-Azure DNS, כדי שהדומיין הראשי (בלי www) יוכל להפנות לאתר.
# ב-box.co.il אי אפשר להפנות את השורש ל-Static Web Apps (אין לו IP קבוע), וב-Azure DNS אפשר (רשומת alias).
#
# מריצים פעמיים, מתיקיית הריפו, במנוי של האתר (MT_SUP):  powershell -ExecutionPolicy Bypass -File .\deploy\azure-dns.ps1
#   ריצה 1: מעתיק את רשומות המייל הקיימות מה-DNS הציבורי, בונה אזור ב-Azure ומדפיס 4 שרתי שמות.
#           אחריה מחליפים ב-box.co.il את שרתי השמות של הדומיין לארבעה האלה.
#   ריצה 2 (אחרי שההחלפה נקלטה, בדרך כלל עד כמה שעות): מחבר גם את www ומציג את מצב התעודות.
# עד שמחליפים שרתי שמות ב-box, שום דבר לא משתנה לגולשים או למייל.
$ErrorActionPreference = 'Stop'

$RG     = if ($env:RG)     { $env:RG }     else { 'rg-schwarzbaum' }
$Name   = if ($env:NAME)   { $env:NAME }   else { 'schwarzbaum-site' }
$Zone   = if ($env:DOMAIN) { $env:DOMAIN } else { 'schwarzbaum.co.il' }

function Check($what) { if ($LASTEXITCODE -ne 0) { throw "נכשל: $what" } }
# פקודות az שאמורות לפעמים להיכשל (למשל "לא נמצא") - בלי לעצור את הסקריפט.
function Try-Az { $ErrorActionPreference = 'Continue'; & az @args 2>$null; $ErrorActionPreference = 'Stop' }
# קריאה מה-DNS הציבורי (Google), לא מהמחשב, כדי לראות את מה שכל העולם רואה.
function Lookup($n, $t) { Resolve-DnsName -Name $n -Type $t -Server 8.8.8.8 -DnsOnly -ErrorAction SilentlyContinue | Where-Object { $_.Type -eq $t } }

Write-Host ("מנוי: " + (az account show --query name -o tsv)); Check 'az account show'
$SiteId   = az staticwebapp show -n $Name -g $RG --query id -o tsv; Check 'קריאת האתר (המנוי הנכון?)'
$SiteHost = az staticwebapp show -n $Name -g $RG --query defaultHostname -o tsv; Check 'קריאת כתובת האתר'

$zoneExists = (Try-Az network dns zone show -g $RG -n $Zone --query name -o tsv) -eq $Zone

if (-not $zoneExists) {
  # ── ריצה 1: בניית האזור ─────────────────────────────────────────────────────
  $mx    = @(Lookup $Zone 'MX')
  $txt   = @(Lookup $Zone 'TXT')
  $dmarc = @(Lookup "_dmarc.$Zone" 'TXT')
  $dkim  = @(Lookup "google._domainkey.$Zone" 'TXT')

  Write-Host "`nרשומות שיועתקו מה-DNS הנוכחי:"
  foreach ($r in $mx)    { Write-Host ("  MX   @          " + $r.Preference + " " + $r.NameExchange) }
  foreach ($r in $txt)   { Write-Host ("  TXT  @          " + ($r.Strings -join '')) }
  foreach ($r in $dmarc) { Write-Host ("  TXT  _dmarc     " + ($r.Strings -join '')) }
  foreach ($r in $dkim)  { Write-Host ("  TXT  google._domainkey  " + (($r.Strings -join '') -replace '^(.{40}).+$', '$1...')) }
  Write-Host "`nאם ב-box.co.il יש רשומות נוספות שלא מופיעות כאן (למשל תת-דומיינים), תגיד ל-Claude לפני שמחליפים שרתי שמות."

  az network dns zone create -g $RG -n $Zone -o none; Check 'יצירת אזור DNS'

  foreach ($r in $mx) {
    az network dns record-set mx add-record -g $RG -z $Zone -n '@' -e $r.NameExchange -p $r.Preference -o none; Check 'MX'
  }
  foreach ($r in $txt) {
    az network dns record-set txt add-record -g $RG -z $Zone -n '@' -v ($r.Strings -join '') -o none; Check 'TXT @'
  }
  foreach ($r in $dmarc) {
    az network dns record-set txt add-record -g $RG -z $Zone -n '_dmarc' -v ($r.Strings -join '') -o none; Check 'TXT _dmarc'
  }
  foreach ($r in $dkim) {
    az network dns record-set txt add-record -g $RG -z $Zone -n 'google._domainkey' -v ($r.Strings -join '') -o none; Check 'TXT DKIM'
  }

  # קוד האימות של Azure לדומיין הראשי (נוצר ב-hostname set). אם הוא כבר הועתק מ-box - לא מוסיפים פעמיים.
  $token = az staticwebapp hostname show -n $Name -g $RG --hostname $Zone --query validationToken -o tsv; Check 'קוד אימות'
  if ($token -and -not ($txt | Where-Object { ($_.Strings -join '') -eq $token })) {
    az network dns record-set txt add-record -g $RG -z $Zone -n '@' -v $token -o none; Check 'TXT אימות'
  }

  # השורש: רשומת alias לאתר עצמו (מתעדכנת לבד אם הכתובות של Azure משתנות). www: CNAME רגיל.
  az network dns record-set a create -g $RG -z $Zone -n '@' --target-resource $SiteId -o none; Check 'alias לשורש'
  az network dns record-set cname set-record -g $RG -z $Zone -n 'www' -c $SiteHost -o none; Check 'CNAME www'

  Write-Host "`nהאזור מוכן. ב-box.co.il, בהגדרות הדומיין $Zone, להחליף את שרתי השמות (Name Servers / DNS) לארבעה האלה:"
  az network dns zone show -g $RG -n $Zone --query nameServers -o tsv
  Write-Host "`nRESULT=NAMESERVERS  אחרי ההחלפה (נקלטת בדרך כלל תוך כמה שעות) להריץ את הסקריפט הזה שוב."
  exit 0
}

# ── ריצה 2: אחרי החלפת שרתי השמות ───────────────────────────────────────────
$ns = @(Lookup $Zone 'NS' | ForEach-Object { $_.NameHost })
if (-not ($ns | Where-Object { $_ -like '*azure-dns*' })) {
  Write-Host "שרתי השמות עדיין לא הוחלפו (או שההחלפה עוד לא נקלטה). כרגע: $($ns -join ', ')"
  Write-Host 'צריכים להיות ארבעה כאלה:'
  az network dns zone show -g $RG -n $Zone --query nameServers -o tsv
  Write-Host 'RESULT=WAITING  להריץ שוב מאוחר יותר.'
  exit 0
}

Write-Host 'שרתי השמות הוחלפו. מחבר את www...'
Try-Az staticwebapp hostname set -n $Name -g $RG --hostname "www.$Zone" -o none
az staticwebapp hostname list -n $Name -g $RG -o table
Write-Host "RESULT=OK  כשהשורה של כל דומיין מראה Ready, האתר ב-https://$Zone וב-https://www.$Zone מוגש מ-Azure עם תעודה."
Write-Host 'אם משהו עוד לא Ready - לחכות קצת ולהריץ שוב; זה בטוח.'
