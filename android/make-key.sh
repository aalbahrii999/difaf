#!/bin/zsh
# Creates the release signing key once. The password goes to the macOS Keychain and is never shown.
set -e
DIR="${DIFAF_KEY_DIR:-$HOME/Difaf-Key}"; ITEM="${DIFAF_KEY_ITEM:-difaf-release-key}"; KS="$DIR/difaf-release.jks"
[ -e "$KS" ] && { echo "المفتاح موجود مسبقًا ولن يُستبدل · The key already exists: $KS"; exit 1; }
export JAVA_HOME="${JAVA_HOME:-$(/usr/libexec/java_home)}"
# A normal window with dots, because a terminal shows nothing while a password is typed.
ask() {
  if [ -n "$DIFAF_KEY_STDIN" ]; then local line; IFS= read -r line; print -r -- "$line"; return; fi
  osascript - "$1" "$2" <<'A'
on run argv
  activate
  return text returned of (display dialog (item 1 of argv) with title "ضفاف · Difaf" default answer "" with hidden answer buttons {"إلغاء", item 2 of argv} default button 2 cancel button 1 with icon note)
end run
A
}
NOTE=""
while :; do
  P1="$(ask "${NOTE}اختر كلمة مرور لمفتاح ضفاف.
12 خانة على الأقل، حروف إنجليزية وأرقام." "التالي")" || { echo "أُلغي ولم يُنشأ شيء · Cancelled"; exit 1; }
  if [[ ! "$P1" =~ '^[A-Za-z0-9._-]{12,}$' ]]; then
    NOTE="لم تُقبل: قصيرة أو فيها رمز أو حرف عربي.

"
  else
    P2="$(ask "اكتب كلمة المرور نفسها مرة ثانية." "إنشاء المفتاح")" || { echo "أُلغي ولم يُنشأ شيء · Cancelled"; exit 1; }
    [ "$P1" = "$P2" ] && break
    NOTE="الكلمتان غير متطابقتين، فلنبدأ من جديد.

"
  fi
  [ -z "$DIFAF_KEY_STDIN" ] || { echo "$NOTE"; exit 1; }
done
mkdir -p -m 700 "$DIR"
DIFAF_P="$P1" "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$KS" -storetype PKCS12 -storepass:env DIFAF_P -alias difaf \
  -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=Difaf" 2>/dev/null
chmod 600 "$KS"
printf 'add-generic-password -U -a difaf -s "%s" -w "%s"\n' "$ITEM" "$P1" | security -i >/dev/null
echo "تم. انسخ الملف وكلمة المرور إلى مكان آمن، فضياعهما يمنع تحديث التطبيق · Done. Back up: $KS"
