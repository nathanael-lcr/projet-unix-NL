#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NOTE=0
CSV_FILE="$SCRIPT_DIR/note.csv"

README_FILE="$SCRIPT_DIR/readme.txt"
if [ -f "$README_FILE" ]; then
  README_LINE=$(grep -m1 -v '^\s*$' "$README_FILE")
  PRENOM=$(echo "$README_LINE" | awk '{print $1}')
  NOM=$(echo "$README_LINE" | awk '{print $2}')
  if [ -z "$NOM" ]; then
    NOM="$PRENOM"
    PRENOM="Inconnu"
  fi
else
  echo "[WARN] readme.txt introuvable, nom/prénom inconnus"
  NOM="Inconnu"
  PRENOM="Inconnu"
fi

echo "============================================"
echo " Correction du projet de : $PRENOM $NOM"
echo "============================================"

echo ""
echo "--- Compilation ---"

if [ -f "$SCRIPT_DIR/factorielle" ]; then
  rm -f "$SCRIPT_DIR/factorielle"
fi

make -C "$SCRIPT_DIR" > /dev/null 2>&1
MAKE_STATUS=$?

if [ -f "$SCRIPT_DIR/factorielle" ]; then
  echo "[OK] Compilation réussie : +2 points"
  NOTE=$((NOTE + 2))
  COMPILE_OK=1
else
  echo "[KO] Compilation échouée : 0 point, note finale = 0"
  COMPILE_OK=0
fi

if [ $COMPILE_OK -eq 0 ]; then
  NOTE=0
  echo ""
  echo "============================================"
  echo " Note finale : $NOTE / 20"
  echo "============================================"

  # Génération CSV
  if [ ! -f "$CSV_FILE" ]; then
    echo "Nom,Prénom,Note" > "$CSV_FILE"
  fi
  echo "'$NOM','$PRENOM',$NOTE" >> "$CSV_FILE"
  echo "CSV mis à jour : $CSV_FILE"
  exit 0
fi

echo ""
echo "--- Cas général (factorielles 1 à 10) ---"

declare -A EXPECTED
EXPECTED[1]=1
EXPECTED[2]=2
EXPECTED[3]=6
EXPECTED[4]=24
EXPECTED[5]=120
EXPECTED[6]=720
EXPECTED[7]=5040
EXPECTED[8]=40320
EXPECTED[9]=362880
EXPECTED[10]=3628800

GENERAL_OK=1
for i in {1..10}; do
  RESULT=$("$SCRIPT_DIR/factorielle" $i 2>/dev/null)
  if [ "$RESULT" != "${EXPECTED[$i]}" ]; then
    echo "[KO] factorielle($i) : attendu=${EXPECTED[$i]}, obtenu='$RESULT'"
    GENERAL_OK=0
  fi
done

if [ $GENERAL_OK -eq 1 ]; then
  echo "[OK] Cas général correct : +5 points"
  NOTE=$((NOTE + 5))
else
  echo "[KO] Cas général incorrect : 0 point"
fi

echo ""
echo "--- Factorielle de 0 ---"

RESULT_0=$("$SCRIPT_DIR/factorielle" 0 2>/dev/null)
if [ "$RESULT_0" = "1" ]; then
  echo "[OK] factorielle(0) = 1 : +3 points"
  NOTE=$((NOTE + 3))
else
  echo "[KO] factorielle(0) : attendu=1, obtenu='$RESULT_0'"
fi

echo ""
echo "--- Signature de la fonction ---"

SIGNATURE="int factorielle( int number )"
if grep -qF "$SIGNATURE" "$SCRIPT_DIR"/*.c "$SCRIPT_DIR"/*.h 2>/dev/null; then
  echo "[OK] Signature correcte trouvée : +2 points"
  NOTE=$((NOTE + 2))
else
  echo "[KO] Signature 'int factorielle( int number )' introuvable"
fi

echo ""
echo "--- Gestion mauvais nombre de paramètres ---"

MSG_NO_PARAM=$("$SCRIPT_DIR/factorielle" 2>/dev/null)
EXPECTED_NO_PARAM="Erreur: Mauvais nombre de parametres"

if [ "$MSG_NO_PARAM" = "$EXPECTED_NO_PARAM" ]; then
  echo "[OK] Message correct (sans paramètre) : +4 points"
  NOTE=$((NOTE + 4))
else
  echo "[KO] Message incorrect : attendu='$EXPECTED_NO_PARAM', obtenu='$MSG_NO_PARAM'"
fi

MSG_MULTI_PARAM=$("$SCRIPT_DIR/factorielle" 1 2 2>/dev/null)

echo ""
echo "--- Gestion nombre négatif ---"

MSG_NEG=$("$SCRIPT_DIR/factorielle" -1 2>/dev/null)
EXPECTED_NEG="Erreur: nombre negatif"

if [ "$MSG_NEG" = "$EXPECTED_NEG" ]; then
  echo "[OK] Message correct (nombre négatif) : +4 points"
  NOTE=$((NOTE + 4))
else
  echo "[KO] Message incorrect : attendu='$EXPECTED_NEG', obtenu='$MSG_NEG'"
fi

echo ""
echo "--- Malus : lignes > 80 caractères ---"

LONG_LINE=0
for f in "$SCRIPT_DIR/main.c" "$SCRIPT_DIR/header.h"; do
  if [ -f "$f" ]; then
    while IFS= read -r line; do
      if [ ${#line} -gt 80 ]; then
        LONG_LINE=1
        echo "[KO] Ligne trop longue dans $(basename $f) : '${line:0:50}...'"
        break 2
      fi
    done < "$f"
  fi
done

if [ $LONG_LINE -eq 0 ]; then
  echo "[OK] Aucune ligne > 80 caractères"
else
  echo "[MALUS] Ligne > 80 caractères détectée : -2 points"
  NOTE=$((NOTE - 2))
fi

echo ""
echo "--- Malus : indentation ---"

BAD_INDENT=0

check_indentation() {
  local file="$1"
  local depth=0

  while IFS= read -r line; do
    stripped="${line#"${line%%[! ]*}"}"  # trim leading spaces
    [ -z "$stripped" ] && continue

    if [[ "$stripped" == \}* ]]; then
      depth=$((depth - 1))
      [ $depth -lt 0 ] && depth=0
    fi

    leading_spaces=0
    for (( i=0; i<${#line}; i++ )); do
      if [ "${line:$i:1}" = " " ]; then
        leading_spaces=$((leading_spaces + 1))
      else
        break
      fi
    done

    expected_spaces=$((depth * 2))

    if [[ "$stripped" == \#* ]]; then
      :
    elif [[ "$stripped" == \{* ]]; then
      if [ $leading_spaces -ne $expected_spaces ]; then
        echo "[KO] Mauvaise indentation dans $(basename $file) : '$line' (attendu $expected_spaces espaces)"
        BAD_INDENT=1
        return
      fi
      depth=$((depth + 1))
    else
      if [ $leading_spaces -ne $expected_spaces ]; then
        echo "[KO] Mauvaise indentation dans $(basename $file) : '$line' (attendu $expected_spaces espaces)"
        BAD_INDENT=1
        return
      fi
    fi

  done < "$file"
}

for f in "$SCRIPT_DIR/main.c" "$SCRIPT_DIR/header.h"; do
  if [ -f "$f" ] && [ $BAD_INDENT -eq 0 ]; then
    check_indentation "$f"
  fi
done

if [ $BAD_INDENT -eq 0 ]; then
  echo "[OK] Indentation correcte"
else
  echo "[MALUS] Indentation incorrecte : -2 points"
  NOTE=$((NOTE - 2))
fi

echo ""
echo "--- Malus : présence du fichier header (.h) ---"

H_FILE=$(find "$SCRIPT_DIR" -maxdepth 1 -name "*.h" | head -1)
if [ -n "$H_FILE" ]; then
  echo "[OK] Fichier header trouvé : $(basename $H_FILE)"
else
  echo "[MALUS] Aucun fichier .h trouvé : -2 points"
  NOTE=$((NOTE - 2))
fi

echo ""
echo "--- Malus : règle make clean ---"

if [ -f "$SCRIPT_DIR/factorielle" ]; then
  make -C "$SCRIPT_DIR" clean > /dev/null 2>&1
  if [ ! -f "$SCRIPT_DIR/factorielle" ]; then
    echo "[OK] make clean fonctionne correctement"
    # Recompiler pour ne pas laisser le projet dans un état cassé
    make -C "$SCRIPT_DIR" > /dev/null 2>&1
  else
    echo "[MALUS] make clean ne supprime pas l'exécutable : -2 points"
    NOTE=$((NOTE - 2))
  fi
else
  echo "[MALUS] Exécutable absent, make clean non vérifiable : -2 points"
  NOTE=$((NOTE - 2))
fi

if [ $NOTE -lt 0 ]; then
  NOTE=0
fi

echo ""
echo "============================================"
echo " Note finale de $PRENOM $NOM : $NOTE / 20"
echo "============================================"

if [ ! -f "$CSV_FILE" ]; then
  echo "Nom,Prénom,Note" > "$CSV_FILE"
  echo "Fichier CSV créé : $CSV_FILE"
fi

echo "'$NOM','$PRENOM',$NOTE" >> "$CSV_FILE"
echo "Note ajoutée au fichier CSV."
