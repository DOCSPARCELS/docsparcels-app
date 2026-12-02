#!/bin/zsh
# AGGIORNA_IPHONE.sh - nota 434 V50 V51
# Sul Mac di Luca: aggiorna il codice, compila l'app iPhone e la carica su App Store Connect,
# mandandola in revisione con rilascio automatico dopo l'approvazione.
#
#   ./AGGIORNA_IPHONE.sh            fa tutto
#   ./AGGIORNA_IPHONE.sh --prova    aggiorna e compila, ma NON carica niente
#
# Lo lancia Luca dal Mac («Aggiorna iPhone») oppure il PC via SSH (voce «Aggiorna app» di AVVIA_SERVER.ps1).
# Niente chiavi qui dentro: i dati della chiave API di App Store Connect stanno solo sul Mac, in
#   ~/chiavi_app/app_store_connect.env
# con tre righe (vedi la guida della nota 434 V50 V51):
#   APP_STORE_CONNECT_ISSUER_ID=...
#   APP_STORE_CONNECT_KEY_IDENTIFIER=...
#   APP_STORE_CONNECT_PRIVATE_KEY=@file:/Users/<utente>/chiavi_app/AuthKey_<KEY_ID>.p8
# Strumenti: Xcode, Flutter, CocoaPods e codemagic-cli-tools (comando app-store-connect).

APPLE_ID_APP="6837154046"   # numero dell'app in App Store Connect
CHIAVI="$HOME/chiavi_app/app_store_connect.env"
PROVA=0
[[ "$1" == "--prova" ]] && PROVA=1

ferma() {
  echo ""
  echo "NON RIUSCITO: $1"
  exit 1
}

# il PC entra via SSH senza leggere ~/.zprofile: si caricano qui i percorsi di Homebrew, Flutter e pipx
[[ -f "$HOME/.zprofile" ]] && source "$HOME/.zprofile"
[[ -f "$HOME/.zshrc" ]] && source "$HOME/.zshrc" 2>/dev/null

cd "$(dirname "$0")" || ferma "non trovo la cartella dell'app."

# 1) controlli
command -v flutter >/dev/null || ferma "Flutter non e' installato o non e' nel PATH."
command -v app-store-connect >/dev/null || ferma "manca app-store-connect: installa codemagic-cli-tools (vedi la guida)."
[[ -f "$CHIAVI" ]] || ferma "manca $CHIAVI con i dati della chiave di App Store Connect."
[[ -f ios/Runner/GoogleService-Info.plist ]] || ferma "manca ios/Runner/GoogleService-Info.plist (file di Firebase, da copiare una volta sola)."
set -a; source "$CHIAVI"; set +a
[[ -n "$APP_STORE_CONNECT_ISSUER_ID" && -n "$APP_STORE_CONNECT_KEY_IDENTIFIER" && -n "$APP_STORE_CONNECT_PRIVATE_KEY" ]] \
  || ferma "in $CHIAVI manca uno dei tre dati della chiave."

# 2) codice aggiornato da GitHub
echo "Aggiorno il codice da GitHub..."
git checkout main >/dev/null 2>&1 || ferma "non riesco a passare al ramo main (ci sono modifiche non salvate sul Mac?)."
git pull --ff-only origin main || ferma "git pull non riuscito: controlla le modifiche locali sul Mac."

# 3) versione e numero di build
VERSIONE=$(grep -E '^version:' pubspec.yaml | sed -E 's/version:[[:space:]]*//; s/\+.*//')
[[ -n "$VERSIONE" ]] || ferma "non trovo la riga «version:» in pubspec.yaml."
echo "Leggo l'ultimo numero di build su App Store Connect..."
USCITA=$(app-store-connect get-latest-testflight-build-number "$APPLE_ID_APP" --all-versions 2>&1) \
  || ferma "non riesco a leggere il numero su App Store Connect: $USCITA"
ULTIMA=$(echo "$USCITA" | grep -Eo '^[0-9]+$' | tail -1)
[[ -n "$ULTIMA" ]] || ferma "risposta di App Store Connect non capita: $USCITA"
NUMERO=$((ULTIMA + 1))
echo "Su App Store Connect l'ultimo numero e' $ULTIMA: questa sara' la versione $VERSIONE ($NUMERO)."

# 4) compilazione dell'.ipa firmato (firma automatica di Xcode con l'account Apple di Luca)
echo "Compilo l'app per iPhone (alcuni minuti)..."
flutter pub get || ferma "flutter pub get non riuscito."
flutter build ipa --release --build-name="$VERSIONE" --build-number="$NUMERO" \
  || ferma "la compilazione non e' riuscita: guarda i messaggi qui sopra (spesso e' la firma in Xcode)."
IPA=$(ls build/ios/ipa/*.ipa 2>/dev/null | head -1)
[[ -n "$IPA" ]] || ferma "non trovo il file .ipa compilato."
echo "File pronto: $IPA"

if (( PROVA )); then
  echo ""
  echo "PROVA RIUSCITA: compilata la versione $VERSIONE ($NUMERO). Non ho caricato niente su App Store Connect."
  exit 0
fi

# 5) caricamento, TestFlight, revisione e rilascio automatico dopo l'approvazione
echo "Carico su App Store Connect e mando in revisione..."
app-store-connect publish --path "$IPA" \
  --testflight \
  --app-store --version-string "$VERSIONE" \
  --release-type AFTER_APPROVAL \
  --cancel-previous-submissions \
  || ferma "il caricamento o l'invio in revisione non e' riuscito: guarda i messaggi qui sopra."

echo ""
echo "TUTTO A POSTO: la versione $VERSIONE ($NUMERO) e' su App Store Connect, mandata in revisione; uscira' da sola appena Apple approva."
