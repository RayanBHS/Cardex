# Carte complète — 1.0.6

Chaque capture géolocalisée possède son propre marqueur photo, dès l'ouverture,
sur la carte et son aperçu d'accueil. Le regroupement ne masque plus les photos
derrière une seule vignette. Les photos récentes sont dessinées au-dessus des
anciennes quand leurs positions se superposent.

La carte complète se cadre initialement sur l'ensemble des captures du filtre
actif. Un appui sur des photos superposées zoome et les écarte toutes en anneaux,
sans pagination ni limite de huit captures. Les grands ensembles se parcourent
en déplaçant la carte : les photos déployées restent attachées à des coordonnées
de carte, et ne se referment plus pendant ce déplacement. Un appui sur le fond
referme le déploiement. Les coordonnées enregistrées des captures sont intactes.

Le moteur de carte ne construit les widgets des marqueurs que dans le champ
visible. Cela n'exclut aucune capture de la carte ; c'est la gestion normale du
hors écran. Une grande quantité de marqueurs simultanément visibles peut encore
coûter du temps de rendu : la fluidité sur appareil reste à mesurer.

Tests : dix photos présentes dès l'ouverture, toutes déployées sans chevauchement,
sélection de la première et de la dernière après déplacement ; séparation de
250 positions sans limite de page ; détection des superpositions avec 10 000 IDs.
