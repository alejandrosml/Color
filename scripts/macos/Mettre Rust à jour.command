#!/bin/bash
# Met a jour le Rust de Homebrew sur ce Mac, et rien d autre.
# Le journal : construction-mac/journal/rust.log
cd "$(dirname "$0")" || exit 1
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:$PATH" HOMEBREW_NO_ENV_HINTS=1
JOURNAL="construction-mac/journal/rust.log"
mkdir -p "$(dirname "$JOURNAL")"
{
  echo "Avant : $(rustc --version 2>&1)"
  brew update && brew upgrade rust
  STATUT=$?
  echo "Apres : $(rustc --version 2>&1)"
  echo "FIN $STATUT"
} 2>&1 | tee "$JOURNAL"
echo
read -r -p "Appuie sur Entree pour fermer cette fenetre." _
