#!/bin/bash
# Build manual do APK (sem Gradle): aapt2 + javac + d8 + zipalign + apksigner
set -e
cd "$(dirname "$0")"
export JAVA_HOME="$PWD/tools/jdk-17.0.21.1+2"
export PATH="$JAVA_HOME/bin:$PATH"
BT="$PWD/tools/android-sdk/build-tools/34.0.0"
ANDROID_JAR="$PWD/tools/android-sdk/platforms/android-34/android.jar"
rm -rf build && mkdir -p build/classes build/dex

# 1) Recursos + manifesto -> APK base
"$BT/aapt2" compile --dir res -o build/res.zip
"$BT/aapt2" link -o build/base.apk -I "$ANDROID_JAR" \
  --manifest AndroidManifest.xml -A assets build/res.zip

# 2) Java -> class -> dex
javac -encoding UTF-8 -source 17 -target 17 -cp "$ANDROID_JAR" -d build/classes \
  src/com/moreiragamerr/lojafortnite/MainActivity.java
"$BT/d8" --lib "$ANDROID_JAR" --min-api 24 --output build/dex \
  build/classes/com/moreiragamerr/lojafortnite/*.class

# 3) Junta dex no APK, alinha e assina (chave debug, sideload)
cd build/dex && zip -q ../base.apk classes.dex && cd ../..
"$BT/zipalign" -f 4 build/base.apk build/aligned.apk
if [ ! -f debug.keystore ]; then
  keytool -genkeypair -keystore debug.keystore -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=MoreiraGamerr, O=MoreiraGamerr, C=BR"
fi
"$BT/apksigner" sign --ks debug.keystore --ks-pass pass:android \
  --ks-key-alias androiddebugkey --key-pass pass:android \
  --out loja-fortnite.apk build/aligned.apk
"$BT/apksigner" verify --verbose loja-fortnite.apk
ls -lh loja-fortnite.apk
