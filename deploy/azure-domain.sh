#!/usr/bin/env bash
# חיבור schwarzbaum.co.il ו-www לאתר ב-Static Web Apps, עם תעודת HTTPS חינמית ש-Azure מחדשת לבד.
# מריצים אחרי azure-create.sh. הסקריפט מדפיס את רשומות ה-DNS שצריך להוסיף אצל מי שמנהל את ה-DNS של הדומיין,
# ומחכה שתאשר לפני כל שלב. עד שה-DNS מתעדכן, האתר הישן (בשרת של SUP) ממשיך לעבוד.
set -euo pipefail

RG=${RG:-rg-schwarzbaum}
NAME=${NAME:-schwarzbaum-site}
DOMAIN=${DOMAIN:-schwarzbaum.co.il}

HOST=$(az staticwebapp show -n "$NAME" -g "$RG" --query defaultHostname -o tsv)

# 1. הדומיין הראשי (בלי www): אימות בעלות ברשומת TXT.
az staticwebapp hostname set -n "$NAME" -g "$RG" --hostname "$DOMAIN" --validation-method dns-txt-token --no-wait -o none
echo "ממתין לקוד האימות..."
TOKEN=""
for _ in $(seq 1 30); do
  TOKEN=$(az staticwebapp hostname show -n "$NAME" -g "$RG" --hostname "$DOMAIN" --query validationToken -o tsv 2>/dev/null || true)
  [ -n "$TOKEN" ] && break; sleep 10
done
[ -n "$TOKEN" ] || { echo "לא התקבל קוד אימות. להריץ שוב בעוד כמה דקות."; exit 1; }

cat <<MSG

להוסיף ב-DNS של $DOMAIN (ולמחוק את רשומת ה-A הקיימת של @ ואת זו של www, שמפנות היום לשרת של SUP):

  TXT    @     $TOKEN
  CNAME  www   $HOST
  ALIAS/ANAME/CNAME-flattening  @  $HOST
     (אם ספק ה-DNS לא תומך ב-ALIAS לשורש: להשאיר את @ כמו שהוא, להפנות רק את www,
      ובשורש להגדיר הפניה ל-https://www.$DOMAIN)

לא לגעת ברשומות MX ו-TXT של המייל.
MSG
read -r -p "הוספת את הרשומות? (Enter להמשך) " _

# 2. www: אימות דרך ה-CNAME עצמו.
az staticwebapp hostname set -n "$NAME" -g "$RG" --hostname "www.$DOMAIN" -o none \
  || echo "www עוד לא אומת (ה-DNS לא התעדכן). להריץ שוב מאוחר יותר; זה בטוח."

az staticwebapp hostname list -n "$NAME" -g "$RG" --query "[].{host:name,status:status}" -o table
echo "RESULT=OK  כשהסטטוס Ready - האתר ב-https://$DOMAIN מוגש מ-Azure, עם תעודה."
