#!/usr/bin/env bash
# הקמה חד-פעמית של האתר ב-Azure Static Web Apps (תוכנית Free).
# מריצים פעם אחת, אחרי az login ו-gh auth login, במנוי שבחרת:  bash deploy/azure-create.sh
# אפשר מ-VS Code (Git Bash) או מ-Azure Cloud Shell (shell.azure.com), שבו az ו-gh כבר מותקנים.
# הסקריפט לא מדפיס את ה-token: הוא מעתיק אותו ישר לסוד של GitHub (דרך gh), כדי שלא יישאר בטרמינל או בקובץ.
set -euo pipefail

RG=${RG:-rg-schwarzbaum}
NAME=${NAME:-schwarzbaum-site}
# Static Web Apps לא זמין באזור ישראל; התוכן מוגש בכל מקרה מרשת עולמית, האזור קובע רק איפה נשמרות ההגדרות.
LOCATION=${LOCATION:-westeurope}
REPO=${REPO:-DavidES2026/Website_meta}

command -v az >/dev/null || { echo "חסר Azure CLI"; exit 1; }
command -v gh >/dev/null || { echo "חסר GitHub CLI (gh). התקנה: winget install GitHub.cli, ואז gh auth login"; exit 1; }
az account show --query "{subscription:name}" -o tsv

az group create -n "$RG" -l "$LOCATION" -o none
az staticwebapp show -n "$NAME" -g "$RG" -o none 2>/dev/null \
  || az staticwebapp create -n "$NAME" -g "$RG" -l "$LOCATION" --sku Free -o none

az staticwebapp secrets list -n "$NAME" -g "$RG" --query properties.apiKey -o tsv \
  | gh secret set AZURE_STATIC_WEB_APPS_API_TOKEN -R "$REPO"

HOST=$(az staticwebapp show -n "$NAME" -g "$RG" --query defaultHostname -o tsv)
# מעלים מהענף הנוכחי, כדי שאפשר לבדוק את האתר בכתובת הזמנית עוד לפני המיזוג ל-main.
# הדומיין עדיין מפנה לשרת הישן, כך שגולשים לא רואים את זה עד שמשנים DNS.
BRANCH=$(git branch --show-current 2>/dev/null || true)
gh workflow run deploy.yml -R "$REPO" --ref "${BRANCH:-main}" || true
echo
echo "RESULT=OK  האתר יעלה בעוד כדקה בכתובת: https://$HOST"
echo "השלב הבא (רק אחרי שבדקת את הכתובת הזו): bash deploy/azure-domain.sh"
