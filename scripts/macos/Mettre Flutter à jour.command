#!/bin/bash
# Donne a ce Mac le Flutter que demandent les sources de Color les plus recentes.
#
# Ce fichier ne fait que trouver Python et passer la main a
# construction-mac/mettre-flutter-a-jour.py.
cd "$(dirname "$0")" || exit 1
ICI="$(pwd)"
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:$PATH:/usr/bin:/bin:/usr/sbin:/sbin"
PROGRAMME="$ICI/construction-mac/mettre-flutter-a-jour.py"
PYTHON=""
for candidat in /opt/homebrew/bin/python3 /usr/local/bin/python3 "$(command -v python3 2>/dev/null)" /usr/bin/python3; do
  if [ -n "$candidat" ] && [ -x "$candidat" ] && "$candidat" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)' 2>/dev/null; then
    PYTHON="$candidat"
    break
  fi
done
if [ -z "$PYTHON" ]; then
  echo "Python 3 est introuvable sur ce Mac."
  exit 1
fi
if [ ! -f "$PROGRAMME" ]; then
  echo "Fichier introuvable : $PROGRAMME"
  exit 1
fi
# caffeinate empeche seulement la mise en veille pendant le travail.
/usr/bin/caffeinate -i "$PYTHON" "$PROGRAMME" "$ICI" "$@"
STATUT=$?
echo
read -r -p "Appuie sur Entree pour fermer cette fenetre." _
exit $STATUT
