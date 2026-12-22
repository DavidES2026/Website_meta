# schwarzbaum.co.il

האתר האישי (כרטיס ביקור). כל קובץ שמוגש לגולשים נמצא בתיקייה `site/`.

## איך מעדכנים

1. עורכים קבצים ב-`site/`: מכאן (Claude), מ-VS Code, או ישר ב-GitHub.
2. שומרים ל-`main` (commit ו-push).
3. תוך כדקה הגרסה החדשה באוויר. אפשר לעקוב בלשונית **Actions** ב-GitHub.

כדי לראות שינוי לפני שהוא עולה: פותחים PR ל-`main`. Azure נותן לו כתובת תצוגה מקדימה, שמופיעה כתגובה ב-PR.

## הקמה (פעם אחת)

הכי פשוט: ב-Azure Cloud Shell (https://shell.azure.com, גם מהטלפון), שבו `az` ו-`gh` כבר מותקנים:

```bash
git clone -b claude/azure-static-site https://github.com/DavidES2026/Website_meta && cd Website_meta
```

```bash
gh auth login
```

```bash
bash deploy/azure-create.sh
```

או מ-VS Code: ב-PowerShell `.\deploy\azure-create.ps1`, או ב-Git Bash `bash deploy/azure-create.sh` (אחרי `az login` ו-`gh auth login`, מתוך תיקיית הריפו).

הסקריפט יוצר את האתר ב-Azure Static Web Apps (Free) ושומר את מפתח הפריסה כסוד ב-GitHub.
אחרי שבדקת את הכתובת הזמנית שהוא מדפיס:

```bash
bash deploy/azure-domain.sh
```

(ב-PowerShell: `.\deploy\azure-domain.ps1`.) הוא מחבר את `schwarzbaum.co.il` ואת `www`, ומדפיס את רשומות ה-DNS שצריך לעדכן.

## מבנה

| קובץ | מה זה |
|---|---|
| `site/index.html` | העמוד הראשי |
| `site/privacy.html` | מדיניות פרטיות |
| `site/style.css` | העיצוב (יום ולילה) |
| `site/fonts/` | הגופנים, מוגשים מהאתר עצמו |
| `site/staticwebapp.config.json` | כותרות אבטחה והפניה של 404 לעמוד הראשי |
| `.github/workflows/deploy.yml` | הפריסה האוטומטית |
