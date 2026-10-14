#!/bin/bash

. "$(dirname "$0")"/common.inc

if ! type scrapy > /dev/null 2>&1; then
	echo "Le binaire scrapy n'existe pas"
	exit 1
fi

if [ $# -ne 1 ]; then
	echo "Il manque un paramètre : CVI attendu"
	exit 2
fi

cvi=$1

if ! test "$PRODOUANE_USER" || ! test "$PRODOUANE_PASS"; then
	echo "Authentification mal configurée dans le fichier de config"
	exit 3
fi

rm -f "./documents/parcellaire-${cvi}.csv"* "./documents/parcellaire-${cvi}-accueil.html"* "./documents/parcellaire-${cvi}-parcellaire.html"*  "./documents/parcellaire-${cvi}-parcellaire.pdf"* "documents/cadastre-${cvi}-parcelles.json"*

CVI="$cvi" PRODOUANE_USER="$PRODOUANE_USER" PRODOUANE_PASS="$PRODOUANE_PASS" node puppeteer_scrapping/prodouane_parcellaire.js

_scrape_status=$?
if test $_scrape_status -ne 0; then
	echo "Erreur lors de l'exécution du scrappeur"
	if ! test -f "$INAO_FILE"; then
		exit "$_scrape_status"
	fi
fi

if test -f "./documents/parcellaire-${cvi}-parcellaire.html"; then
	sed -i '/^<?xml /id' "./documents/parcellaire-${cvi}-accueil.html"
	sed -i '/^<?xml /id' "./documents/parcellaire-${cvi}-parcellaire.html"
	python posttraitement/parcellaire_html_to_csv.py "$cvi" 2>&1
fi

if ! test -f "documents/parcellaire-${cvi}.csv" && test -f "$INAO_FILE"; then
	grep "$cvi" $INAO_FILE | awk -F ';' '{idu=substr($4,1,2)substr($4,4,12); gsub(" ", "0", idu); print "INAO;"$17";"$19";"$18";;;;;"idu";"$9";"$10";"$1";"$2";"$26" - "$25";"$28";"$36";"$5";"$35";"$37";"$38";"$33";;"$39}' > "documents/parcellaire-${cvi}.csv.tmp"
	if test -s "documents/parcellaire-${cvi}.csv.tmp"; then
		echo -n "Origine;CVI Operateur;Siret Operateur;Nom Operateur;Adresse Operateur;CP Operateur;Commune Operateur;Email Operateur;IDU;Commune;Lieu dit;Section;" > "documents/parcellaire-${cvi}.csv"
                echo "Numero parcelle;Produit;Cepage;Superficie;Superficie cadastrale;Campagne;Ecart pied;Ecart rang;Mode savoir faire;Statut;Date MaJ" >> "documents/parcellaire-${cvi}.csv"
		cat  "documents/parcellaire-${cvi}.csv.tmp" >> "documents/parcellaire-${cvi}.csv"
		rm "documents/parcellaire-${cvi}.csv.tmp"
	fi

fi

if test -f "documents/parcellaire-${cvi}.csv"; then
	python posttraitement/parcellaire_csv_to_geojson.py ${cvi}
fi

if ! test -f "documents/parcellaire-${cvi}.csv" || ! test -f "documents/parcellaire-${cvi}-accueil.html" || ! test -f "documents/parcellaire-${cvi}-parcellaire.html" || ! test -f "documents/parcellaire-${cvi}-parcellaire.pdf" || ! test -f "documents/cadastre-${cvi}-parcelles.json" ; then
	rename 's/(\..*)/$1.error/' "documents/parcellaire-${cvi}.csv" "./documents/parcellaire-${cvi}-accueil.html" "./documents/parcellaire-${cvi}-parcellaire.html"  "./documents/parcellaire-${cvi}-parcellaire.pdf" "documents/cadastre-${cvi}-parcelles.json"
	echo "Échec du scraping"
	exit 4
fi
