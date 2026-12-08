#!/bin/bash
# App Android do Coral Village. Roteiro em docs/APP-ANDROID.md.
#   montar.sh teste     APK com a chave de debug, para celular simulado ou de teste
#   montar.sh chave     cria a chave oficial (uma vez so; pede a senha na tela)
#   montar.sh celular   APK com a chave oficial, para instalar direto e ver o app sem a barra do Chrome
#   montar.sh oficial   .aab assinado com a chave oficial, para a Play Console
set -euo pipefail

pasta="$(cd "$(dirname "$0")" && pwd)"
saida="$pasta/saida"
chave="${CORAL_CHAVE:-$HOME/Chaves/coral-village/coral-upload.p12}"
apelido=coral
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
# O Gradle deste projeto nao roda com o Java 25 do Android Studio.
export JAVA_HOME="${CORAL_JAVA_HOME:-$HOME/.bubblewrap/jdk/jdk-17.0.21.1+2/Contents/Home}"
java="$JAVA_HOME/bin"

gerar() {
  node "$pasta/gerar.mjs"
  mkdir -p "$saida"
  versao="$(node -p "const m=require('$pasta/twa-manifest.json'); m.appVersion+'-'+m.appVersionCode")"
}

compilar() { (cd "$pasta/projeto" && sh ./gradlew --no-daemon --console=plain "$1"); }

case "${1:-}" in
  teste)
    gerar
    compilar assembleDebug
    cp "$pasta/projeto/app/build/outputs/apk/debug/app-debug.apk" "$saida/coral-$versao-teste.apk"
    echo "Pronto: $saida/coral-$versao-teste.apk"
    ;;
  chave)
    if [ -e "$chave" ]; then echo "A chave ja existe em $chave. Nada foi alterado."; exit 1; fi
    mkdir -p "$(dirname "$chave")" && chmod 700 "$(dirname "$chave")"
    echo "Escolha uma senha longa e guarde no gerenciador de senhas. Ela nao aparece enquanto voce digita."
    "$java/keytool" -genkeypair -keystore "$chave" -storetype PKCS12 -alias "$apelido" \
      -keyalg RSA -keysize 4096 -validity 10950 -dname "CN=Coral Village Residence, C=BR"
    chmod 600 "$chave"
    echo "Chave criada em $chave. Guarde uma copia fora deste computador."
    ;;
  celular)
    if [ ! -e "$chave" ]; then echo "Falta a chave oficial. Rode antes: montar.sh chave"; exit 1; fi
    gerar
    compilar assembleRelease
    ferramentas="$ANDROID_HOME/build-tools/$(ls "$ANDROID_HOME/build-tools" | sort -V | tail -1)"
    pacote="$saida/coral-$versao-celular.apk"
    rm -f "$pacote"
    "$ferramentas/zipalign" -p 4 "$pasta/projeto/app/build/outputs/apk/release/app-release-unsigned.apk" "$pacote"
    export PATH="$java:$PATH"
    "$ferramentas/apksigner" sign --ks "$chave" --ks-type PKCS12 --ks-key-alias "$apelido" "$pacote" \
      || { rm -f "$pacote"; exit 1; }
    rm -f "$pacote.idsig"
    "$ferramentas/apksigner" verify "$pacote"
    echo "Pronto: $pacote"
    ;;
  oficial)
    if [ ! -e "$chave" ]; then echo "Falta a chave oficial. Rode antes: montar.sh chave"; exit 1; fi
    gerar
    compilar bundleRelease
    pacote="$saida/coral-$versao.aab"
    rm -f "$pacote"
    "$java/jarsigner" -keystore "$chave" -storetype PKCS12 -sigalg SHA256withRSA -digestalg SHA-256 \
      -signedjar "$pacote" "$pasta/projeto/app/build/outputs/bundle/release/app-release.aab" "$apelido"
    "$java/jarsigner" -verify "$pacote" | grep -q "jar verified" || { echo "A assinatura nao confere."; rm -f "$pacote"; exit 1; }
    echo "Pronto: $pacote"
    echo "Impressao da chave de upload:"
    "$java/keytool" -printcert -jarfile "$pacote" | grep "SHA256:"
    ;;
  *)
    sed -n '3,6s/^# *//p' "$0"; exit 1
    ;;
esac
