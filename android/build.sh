#!/bin/zsh
set -e
cd "${0:A:h}"
SDK="$HOME/Library/Android/sdk"; BT="$SDK/build-tools/36.0.0"; JAR="$SDK/platforms/android-36/android.jar"
export JAVA_HOME="${JAVA_HOME:-$(/usr/libexec/java_home)}"; export PATH="$JAVA_HOME/bin:$PATH"
rm -rf build/gen build/classes build/dex
mkdir -p build/gen build/classes build/dex
"$BT/aapt2" compile --dir res -o build/res.zip
"$BT/aapt2" link -I "$JAR" --manifest AndroidManifest.xml --java build/gen -o build/base.apk build/res.zip ${=LINK_ARGS}
javac -nowarn --release 17 -cp "$JAR" -d build/classes src/app/difaf/*.java build/gen/app/difaf/R.java
"$BT/d8" --release --min-api 33 --lib "$JAR" --output build/dex build/classes/app/difaf/*.class
(cd build/dex && zip -q -j ../base.apk classes.dex)
"$BT/zipalign" -f 4 build/base.apk build/aligned.apk
# A release is signed with DIFAF_KEYSTORE and DIFAF_KEYSTORE_PASS. Without them a throwaway development key is used.
if [ -z "$DIFAF_KEYSTORE" ]; then
export DIFAF_KEYSTORE="$PWD/dev.jks" DIFAF_KEYSTORE_PASS=android
[ -f dev.jks ] || keytool -genkeypair -keystore dev.jks -storepass android -keypass android -alias local -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Difaf development" 2>/dev/null
fi
"$BT/apksigner" sign --ks "$DIFAF_KEYSTORE" --ks-pass env:DIFAF_KEYSTORE_PASS --out build/Difaf.apk build/aligned.apk
"$BT/apksigner" verify build/Difaf.apk && echo "built build/Difaf.apk"
