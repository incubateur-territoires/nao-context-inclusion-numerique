# `main.subvention` — Subventions de l'État par poste Conseiller numérique

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne de `main.subvention` regroupe, pour **un poste Conseiller numérique** (un idPoste), l'ensemble des financements de l'État qui s'y rattachent : conventions, périodes de financement, montants conventionnés, bonifications, avoirs et versements, pour chacune des enveloppes du dispositif — lancement (V1, financée par la DGCL) et renouvellement (V2, financée par la DITP ou la DGE).

La table est alimentée exclusivement par le DAG `schema-idPoste.py`, à partir du fichier de pilotage national du dispositif (tableau de pilotage CoNum), toutes les deux semaines. Elle est lue par l'application MIN via la vue `min.postes_conseiller_numerique_synthese` (montants conventionnés et versés par poste et par structure). Les règles détaillées (enveloppes, agrégation, bonifications, vérifications) sont décrites dans [`docs/reference/regles/subventions-conseiller-numerique.md`](../regles/subventions-conseiller-numerique.md).

## Identité et clés
- Clé primaire : `id` (entier généré automatiquement)
- Clés uniques : aucune en base (une ligne par idPoste en pratique)
- Clés étrangères : `poste_id` → `main.poste.id` (suppression et mise à jour en cascade)
- Volumétrie indicative : ~5 100 lignes, une par idPoste (base dev au 2026-10-22)

## Cycle de vie
La table est **intégralement rechargée** à chaque exécution du DAG `schema-idPoste.py`, après le rechargement de [`main.poste`](main.poste.md) (dont la remise à zéro supprime déjà, en cascade, les subventions). Le fichier source comporte une ligne par conseiller affecté ; l'import les **agrège par idPoste** : les montants sont additionnés, la bonification est prise une seule fois (valeur maximale) et les dates sont reprises de la première ligne. Un idPoste absent de `main.poste` est écarté.

Un **montant nul est enregistré comme vide** : l'absence de valeur signifie « pas de montant » (enveloppe non mobilisée, versement non encore effectué), et non une information manquante.

Le cycle d'une subvention, tel que reflété par les colonnes, est le suivant :
1. **Décision et conventionnement** : la structure signe une convention avec l'État pour l'enveloppe (dates `date_debut_convention_*` / `date_fin_convention_*`) ; l'état du dossier est suivi dans `main.poste` (`etat_instruction_v1`, `etat_instruction_v2`).
2. **Engagement** : le montant conventionné est fixé (`montant_subvention_v1`, `montant_subvention_v2` bonification comprise).
3. **Période de financement** : le poste est financé entre `date_debut_financement_*` et `date_fin_financement_*` ; `mois_utilises_periode_financement_*` mesure la consommation de cette période.
4. **Versements** : V1 en un montant cumulé (`montant_versement_v1`), V2 en trois tranches datées (`versement_1_v2` à `versement_3_v2`).
5. **Régularisation** : les avoirs (`montant_avoir_v1`, `montant_avoir_v2`, négatifs) constatent les sommes à reprendre, par exemple après un départ ou une vacance du poste *(sens à confirmer)*.

## Choix de conception
- **Natures de subvention — deux enveloppes, trois financeurs** : l'enveloppe **V1** (lancement, 2021-2023, Plan France Relance) est financée par la **DGCL** (Direction générale des collectivités locales) ; l'enveloppe **V2** (renouvellement, 2023-2025 et au-delà) est financée par la **DITP** (Direction interministérielle de la transformation publique) ou la **DGE** (Direction générale des entreprises). Le montant de base est de 50 000 € par poste sur 24 mois pour chaque enveloppe ; seule la V2 prévoit une bonification de 7 500 € (quartier prioritaire de la politique de la ville) ou 10 125 € (quartier prioritaire renforcé), selon le lieu de permanence du conseiller.
- **Une ligne par poste, colonnes par financeur** (V048, mars 2026) : le modèle initial (V004) comportait une ligne par poste et par source de financement ; il a été remplacé par une ligne unique par poste portant des colonnes dédiées à la DGCL, à la DITP et à la DGE. Les vues de restitution reconstituent au besoin une ligne par financeur.
- **Le montant V2 inclut la bonification** : `montant_subvention_v2` est le total conventionné, bonification comprise ; `montant_bonification_v2` isole la bonification. Pour obtenir la subvention de base, soustrayez la bonification ; ne les additionnez jamais.
- **Rattachement au poste, pas à la structure ni au conseiller** : la subvention finance une place (l'idPoste). Comme `main.poste` peut compter plusieurs lignes pour un même idPoste (une par conseiller successif), `poste_id` pointe vers **l'une** de ces lignes, sans signification particulière : pour retrouver la structure ou les autres lignes du poste, joignez par `main.poste.poste_conum_id`.
- **Montants en euros entiers** : tous les montants sont exprimés en euros, sans décimales. Le caractère hors taxes ou toutes taxes comprises n'est pas documenté *(sens à confirmer)* — s'agissant de subventions, la notion de TVA ne s'applique en principe pas.

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-technique-id) | entier | oui (généré) | Identifiant technique |
| [`poste_id`](#poste-financé-poste_id) | entier | oui | Poste financé |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création de la ligne |
| [`updated_at`](#date-de-mise-à-jour-updated_at) | horodatage | non | Date de dernière écriture |
| [`date_debut_convention_dgcl`](#début-de-convention-dgcl-date_debut_convention_dgcl) | date | non | Début / signature de la convention V1 (DGCL) |
| [`date_debut_financement_dgcl`](#début-de-financement-dgcl-date_debut_financement_dgcl) | date | non | Début de la période de financement DGCL |
| [`date_fin_convention_dgcl`](#fin-de-convention-dgcl-date_fin_convention_dgcl) | date | non | Fin de la convention V1 (DGCL) |
| [`date_fin_financement_dgcl`](#fin-de-financement-dgcl-date_fin_financement_dgcl) | date | non | Fin de la période de financement DGCL |
| [`mois_utilises_periode_financement_dgcl`](#mois-consommés-dgcl-mois_utilises_periode_financement_dgcl) | entier | non | Mois consommés sur la période DGCL |
| [`date_debut_convention_ditp`](#début-de-convention-v2-ditp-date_debut_convention_ditp) | date | non | Début / signature de la convention V2 |
| [`date_debut_financement_ditp`](#début-de-financement-ditp-date_debut_financement_ditp) | date | non | Début de la période de financement DITP |
| [`date_fin_convention_ditp`](#fin-de-convention-v2-ditp-date_fin_convention_ditp) | date | non | Fin de la convention V2 |
| [`date_fin_financement_ditp`](#fin-de-financement-ditp-date_fin_financement_ditp) | date | non | Fin de la période de financement DITP |
| [`mois_utilises_periode_financement_ditp`](#mois-consommés-ditp-mois_utilises_periode_financement_ditp) | entier | non | Mois consommés sur la période DITP |
| [`date_debut_convention_dge`](#début-de-convention-v2-dge-date_debut_convention_dge) | date | non | Début / signature de la convention V2 (copie) |
| [`date_debut_financement_dge`](#début-de-financement-dge-date_debut_financement_dge) | date | non | Début de la période de financement DGE |
| [`date_fin_convention_dge`](#fin-de-convention-v2-dge-date_fin_convention_dge) | date | non | Fin de la convention V2 (copie) |
| [`date_fin_financement_dge`](#fin-de-financement-dge-date_fin_financement_dge) | date | non | Fin de la période de financement DGE |
| [`mois_utilises_periode_financement_dge`](#mois-consommés-dge-mois_utilises_periode_financement_dge) | entier | non | Mois consommés sur la période DGE |
| [`montant_subvention_v1`](#montant-conventionné-v1-montant_subvention_v1) | entier (€) | non | Montant conventionné V1 |
| [`montant_versement_v1`](#montant-versé-v1-montant_versement_v1) | entier (€) | non | Montant versé V1 |
| [`montant_avoir_v1`](#avoirs-v1-montant_avoir_v1) | entier (€) | non | Avoirs V1 |
| [`montant_bonification_v2`](#bonification-v2-montant_bonification_v2) | entier (€) | non | Bonification territoire prioritaire V2 |
| [`montant_subvention_v2`](#montant-conventionné-v2-montant_subvention_v2) | entier (€) | non | Montant conventionné V2, bonification comprise |
| [`montant_avoir_v2`](#avoirs-v2-montant_avoir_v2) | entier (€) | non | Avoirs V2 |
| [`versement_1_v2`](#1re-tranche-v2-versement_1_v2) | entier (€) | non | 1re tranche versée V2 |
| [`versement_2_v2`](#2e-tranche-v2-versement_2_v2) | entier (€) | non | 2e tranche versée V2 |
| [`versement_3_v2`](#3e-tranche-v2-versement_3_v2) | entier (€) | non | 3e tranche versée V2 |
| [`date_versement_1_v2`](#date-de-la-1re-tranche-v2-date_versement_1_v2) | date | non | Date de la 1re tranche V2 |
| [`date_versement_2_v2`](#date-de-la-2e-tranche-v2-date_versement_2_v2) | date | non | Date de la 2e tranche V2 |
| [`date_versement_3_v2`](#date-de-la-3e-tranche-v2-date_versement_3_v2) | date | non | Date de la 3e tranche V2 |

### **Identifiant technique** — `id`
- Type : entier · Remplissage : généré automatiquement
- Alimenté par : base de données

Identifiant interne, renuméroté à chaque rechargement.

*Exemple : 2048*

### **Poste financé\*** — `poste_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : correspondance entre l'idPoste du fichier de pilotage et `main.poste` · Lien : [`main.poste`](main.poste.md)

Référence technique vers une ligne de `main.poste` portant l'idPoste financé. Cet identifiant change à chaque rechargement et ne désigne qu'une des lignes de l'idPoste : passez par `main.poste.poste_conum_id` pour un rapprochement fiable.

*Exemple : 1542*

### **Date de création** — `created_at`
- Type : horodatage · Remplissage : automatique · Défaut : heure courante

Date d'insertion de la ligne, c'est-à-dire du dernier rechargement.

*Exemple : 2026-10-08 08:31:40*

### **Date de mise à jour** — `updated_at`
- Type : horodatage · Remplissage : automatique

Positionnée automatiquement à chaque insertion et modification de la ligne.

*Exemple : 2026-10-08 08:31:40*

### **Début de convention DGCL** — `date_debut_convention_dgcl`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de début / signature de convention V1 » du fichier de pilotage

Date de début (ou de signature) de la convention de l'enveloppe V1 entre la structure et l'État. Quelques dates très anciennes (2012) proviennent du fichier source.

*Exemple : 2021-04-12*

### **Début de financement DGCL** — `date_debut_financement_dgcl`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de début de financement DGCL » du fichier de pilotage

Point de départ de la période pendant laquelle le poste est financé par l'enveloppe V1.

*Exemple : 2021-06-01*

### **Fin de convention DGCL** — `date_fin_convention_dgcl`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de fin de convention V1 » du fichier de pilotage

Échéance de la convention V1.

*Exemple : 2023-05-31*

### **Fin de financement DGCL** — `date_fin_financement_dgcl`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de fin de financement DGCL » du fichier de pilotage

Fin de la période de financement V1 du poste.

*Exemple : 2023-05-31*

### **Mois consommés DGCL** — `mois_utilises_periode_financement_dgcl`
- Type : entier · Remplissage : facultatif
- Alimenté par : colonne « mois consommés sur la période de financement DGCL » du fichier de pilotage

Nombre de mois effectivement utilisés (poste occupé) sur la période de financement V1, sur une base théorique de 24 mois. Quelques valeurs supérieures à 36 sont observées *(sens à confirmer)*.

*Exemple : 22*

### **Début de convention V2 (DITP)** — `date_debut_convention_ditp`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de début / signature de convention V2 » du fichier de pilotage

Date de début (ou de signature) de la convention de l'enveloppe de renouvellement V2. Le fichier source ne distingue pas la convention DITP de la convention DGE : la même date alimente aussi `date_debut_convention_dge`.

*Exemple : 2023-03-20*

### **Début de financement DITP** — `date_debut_financement_ditp`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de début de financement DITP » du fichier de pilotage

Point de départ de la période de financement V2 assurée par la DITP. Renseignée seulement pour les postes financés par la DITP.

*Exemple : 2023-06-01*

### **Fin de convention V2 (DITP)** — `date_fin_convention_ditp`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de fin de convention V2 » du fichier de pilotage

Échéance de la convention V2 (identique à `date_fin_convention_dge`).

*Exemple : 2026-05-31*

### **Fin de financement DITP** — `date_fin_financement_ditp`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de fin de financement DITP » du fichier de pilotage

Fin de la période de financement DITP du poste.

*Exemple : 2025-05-31*

### **Mois consommés DITP** — `mois_utilises_periode_financement_ditp`
- Type : entier · Remplissage : facultatif
- Alimenté par : colonne « mois consommés sur la période de financement DITP » du fichier de pilotage

Nombre de mois utilisés sur la période de financement DITP.

*Exemple : 18*

### **Début de convention V2 (DGE)** — `date_debut_convention_dge`
- Type : date · Remplissage : facultatif
- Alimenté par : même colonne source que `date_debut_convention_ditp`

Copie de la date de début de convention V2 : les deux colonnes sont toujours identiques. Elle ne permet donc pas, à elle seule, de savoir si le poste est financé par la DGE ; utilisez plutôt `date_debut_financement_dge`.

*Exemple : 2023-03-20*

### **Début de financement DGE** — `date_debut_financement_dge`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de début de financement DGE » du fichier de pilotage

Point de départ de la période de financement V2 assurée par la DGE. Renseignée seulement pour les postes financés par la DGE (~1 900 postes).

*Exemple : 2024-01-01*

### **Fin de convention V2 (DGE)** — `date_fin_convention_dge`
- Type : date · Remplissage : facultatif
- Alimenté par : même colonne source que `date_fin_convention_ditp`

Copie de la date de fin de convention V2 (identique à `date_fin_convention_ditp`).

*Exemple : 2026-05-31*

### **Fin de financement DGE** — `date_fin_financement_dge`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date de fin de financement DGE » du fichier de pilotage

Fin de la période de financement DGE du poste.

*Exemple : 2025-12-31*

### **Mois consommés DGE** — `mois_utilises_periode_financement_dge`
- Type : entier · Remplissage : facultatif
- Alimenté par : colonne « mois consommés sur la période de financement DGE » du fichier de pilotage

Nombre de mois utilisés sur la période de financement DGE.

*Exemple : 12*

### **Montant conventionné V1** — `montant_subvention_v1`
- Type : entier, en euros · Remplissage : facultatif (vide = pas de subvention V1)
- Alimenté par : colonne « montant subventions total (= AE total) V1 » du fichier de pilotage, additionnée sur les lignes du poste

Montant de la subvention engagée par la DGCL au titre de l'enveloppe de lancement (autorisation d'engagement), sans bonification. Base de 50 000 € par poste sur 24 mois ; la somme sur les lignes du poste peut dépasser ce montant lorsque plusieurs conseillers se sont succédé. Une trentaine de postes affichent des montants supérieurs à 100 000 € (jusqu'à plusieurs millions) et une valeur négative existe : à vérifier dans le fichier source *(sens à confirmer)*. HT/TTC non documenté *(sens à confirmer)*.

*Exemple : 50000*

### **Montant versé V1** — `montant_versement_v1`
- Type : entier, en euros · Remplissage : facultatif (vide = rien versé)
- Alimenté par : colonne « montant versement DGCL » du fichier de pilotage, additionnée sur les lignes du poste

Montant effectivement versé à la structure au titre de l'enveloppe V1 (cumul de tous les versements). HT/TTC non documenté *(sens à confirmer)*.

*Exemple : 50000*

### **Avoirs V1** — `montant_avoir_v1`
- Type : entier, en euros · Remplissage : facultatif (vide = pas d'avoir)
- Alimenté par : colonne « avoir V1 » du fichier de pilotage, additionnée sur les lignes du poste

Montant à reprendre sur la subvention V1, exprimé en valeur **négative** (de −54 000 € à −693 € observés). Concerne environ 220 postes. Le motif (vacance, départ anticipé…) n'est pas renseigné *(sens à confirmer)*.

*Exemple : -12500*

### **Bonification V2** — `montant_bonification_v2`
- Type : entier, en euros · Remplissage : facultatif (vide = pas de bonification)
- Alimenté par : colonne « bonifications découlant du lieu de permanence » du fichier de pilotage, valeur maximale sur les lignes du poste

Bonification accordée au poste au titre de l'enveloppe V2 lorsque le lieu de permanence du conseiller se situe en quartier prioritaire de la politique de la ville (7 500 €) ou en quartier prioritaire renforcé (10 125 €). Elle est **déjà incluse** dans `montant_subvention_v2`. Prise une seule fois par poste, même si plusieurs conseillers se sont succédé.

Valeurs possibles : `7500` | `10125`
*Exemple : 7500*

### **Montant conventionné V2** — `montant_subvention_v2`
- Type : entier, en euros · Remplissage : facultatif (vide = pas de subvention V2)
- Alimenté par : colonne « montant subventions total (= AE total) » du fichier de pilotage, additionnée sur les lignes du poste

Montant total engagé au titre de l'enveloppe de renouvellement (DITP ou DGE), **bonification comprise** : 50 000 € de base + 0, 7 500 ou 10 125 € de bonification. Pour la subvention de base, calculez `montant_subvention_v2 − montant_bonification_v2`. HT/TTC non documenté *(sens à confirmer)*.

*Exemple : 57500*

### **Avoirs V2** — `montant_avoir_v2`
- Type : entier, en euros · Remplissage : facultatif (vide = pas d'avoir)
- Alimenté par : colonne « avoir V2 » du fichier de pilotage, additionnée sur les lignes du poste

Montant à reprendre sur la subvention V2, exprimé en valeur **négative** (de −44 000 € à −250 € observés). Concerne environ 340 postes *(motif à confirmer)*.

*Exemple : -8000*

### **1re tranche V2** — `versement_1_v2`
- Type : entier, en euros · Remplissage : facultatif (vide = non versée)
- Alimenté par : colonne « montant versement 1re tranche » du fichier de pilotage, additionnée sur les lignes du poste

Montant de la première tranche versée au titre de l'enveloppe V2. HT/TTC non documenté *(sens à confirmer)*.

*Exemple : 28750*

### **2e tranche V2** — `versement_2_v2`
- Type : entier, en euros · Remplissage : facultatif (vide = non versée)
- Alimenté par : colonne « montant versement 2e tranche » du fichier de pilotage, additionnée sur les lignes du poste

Montant de la deuxième tranche versée au titre de l'enveloppe V2.

*Exemple : 17250*

### **3e tranche V2** — `versement_3_v2`
- Type : entier, en euros · Remplissage : facultatif (vide = non versée)
- Alimenté par : colonne « montant versement 3e tranche » du fichier de pilotage, additionnée sur les lignes du poste

Montant de la troisième et dernière tranche versée au titre de l'enveloppe V2 (solde).

*Exemple : 11500*

### **Date de la 1re tranche V2** — `date_versement_1_v2`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date versement 1re tranche » du fichier de pilotage

Date de versement de la première tranche V2.

*Exemple : 2023-11-15*

### **Date de la 2e tranche V2** — `date_versement_2_v2`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date versement 2e tranche » du fichier de pilotage

Date de versement de la deuxième tranche V2.

*Exemple : 2024-10-02*

### **Date de la 3e tranche V2** — `date_versement_3_v2`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne « date versement 3e tranche » du fichier de pilotage

Date de versement de la troisième tranche V2 (observée jusqu'en 2028 : date prévisionnelle probable *(sens à confirmer)*).

*Exemple : 2025-09-18*
