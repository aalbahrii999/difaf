#!/bin/zsh
# Creates the release signing key once. The password goes to the macOS Keychain and is never shown.
set -e
DIR="${DIFAF_KEY_DIR:-$HOME/Difaf-Key}"; ITEM="${DIFAF_KEY_ITEM:-difaf-release-key}"; KS="$DIR/difaf-release.jks"
[ -e "$KS" ] && { echo "المفتاح موجود مسبقًا ولن يُستبدل · The key already exists: $KS"; exit 1; }
export JAVA_HOME="${JAVA_HOME:-$(/usr/libexec/java_home)}"
echo "اختر كلمة مرور لمفتاح ضفاف (12 حرفًا إنجليزيًا أو رقمًا على الأقل). لن تظهر أثناء الكتابة."
read -rs "P1?كلمة المرور · Password: "; echo
read -rs "P2?أعدها · Again: "; echo
[ "$P1" = "$P2" ] || { echo "غير متطابقتين، أعد التشغيل · They differ, run this again"; exit 1; }
[[ "$P1" =~ '^[A-Za-z0-9._-]{12,}$' ]] || { echo "12 خانة على الأقل من A-Z a-z 0-9 . _ - · At least 12 of these characters"; exit 1; }
mkdir -p -m 700 "$DIR"
DIFAF_P="$P1" "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$KS" -storetype PKCS12 -storepass:env DIFAF_P -alias difaf \
  -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=Difaf" 2>/dev/null
chmod 600 "$KS"
printf 'add-generic-password -U -a difaf -s "%s" -w "%s"\n' "$ITEM" "$P1" | security -i >/dev/null
echo "تم. انسخ الملف وكلمة المرور إلى مكان آمن، فضياعهما يمنع تحديث التطبيق · Done. Back up: $KS"
