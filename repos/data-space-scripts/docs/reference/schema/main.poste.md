# `main.poste` — Postes Conseiller numérique (idPoste)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne de `main.poste` décrit l'occupation d'un **poste financé du dispositif Conseiller numérique France Services** : un identifiant de poste (l'« idPoste »), la structure employeuse qui le porte et, le cas échéant, le conseiller numérique qui l'occupe ou l'a occupé. Un même idPoste peut donc apparaître sur plusieurs lignes, une par conseiller successif (jusqu'à 6 lignes observées pour un même idPoste).

La table est alimentée exclusivement par le DAG `schema-idPoste.py`, à partir du fichier de pilotage national du dispositif (tableau de pilotage CoNum, maintenu côté ANCT/État), toutes les deux semaines. Elle est consommée par l'application MIN (vue `min.postes_conseiller_numerique_synthese`, fiche « postes Conseiller numérique » d'une structure) et sert de point d'ancrage aux subventions ([`main.subvention`](main.subvention.md)).

## Identité et clés
- Clé primaire : `id` (entier généré automatiquement)
- Clés uniques : `(poste_conum_id, structure_id, personne_id)` (contrainte `poste_ukey`)
- Clés étrangères :
  - `structure_id` → `main.structure_administrative.id` (structure employeuse, depuis V078)
  - `personne_id` → `main.personne.id` (conseiller numérique)
- Contraintes de contrôle : `etat` ∈ {`vacant`, `occupe`, `rendu`} ; `typologie` ∈ {`conum`, `coordo`, `dns`} ; un poste `rendu` doit porter une `date_rendu_poste`.
- Volumétrie indicative : ~8 800 lignes pour ~5 100 idPostes distincts et ~3 600 structures employeuses (base dev au 2026-10-22)

## Cycle de vie
La table est **intégralement rechargée** à chaque exécution du DAG `schema-idPoste.py` : elle est vidée (avec remise à zéro de la numérotation des `id`, et suppression en cascade des subventions associées), puis remplie à nouveau à partir du fichier de pilotage. Il n'y a ni suppression logique ni historisation : l'état d'un poste est celui du dernier fichier reçu.

Conséquences pour les consommateurs :
- **`id` n'est pas un identifiant stable** : il change à chaque rechargement. Pour désigner durablement un poste, utilisez `poste_conum_id` (l'idPoste), éventuellement associé à `structure_id`.
- Un poste qui disparaît du fichier source disparaît de la table au run suivant.
- Avant tout rechargement, une garde de volume bloque le run si le fichier reçu contient nettement moins de contrats que la base (export partiel suspecté) : la base reste alors inchangée.

L'application MIN dispose d'un droit de mise à jour (sans suppression) sur cette table pour repointer `structure_id` lors de la fusion de structures en doublon (V113). Une telle modification est écrasée au rechargement suivant si le fichier source n'a pas été corrigé.

Le lien conseiller ↔ structure (affectation active ou non) est dérivé des contrats, pas des postes : voir [`main.contrat`](main.contrat.md) et [`docs/reference/sources/conseillers-numeriques.md`](../sources/conseillers-numeriques.md).

## Choix de conception
- **Ce qu'est un idPoste** : l'idPoste (`poste_conum_id`) est l'identifiant attribué par le dispositif à une **unité de financement** — un emploi de conseiller numérique (ou de coordinateur) financé par l'État et attribué à une structure. Il existe indépendamment de la personne qui l'occupe : un poste peut être vacant, occupé, puis rendu par la structure.
- **Poste ≠ contrat** : le poste est la place financée (côté État et structure) ; le contrat ([`main.contrat`](main.contrat.md)) est l'engagement de travail entre une personne et la structure employeuse. Un idPoste voit se succéder plusieurs contrats (départ, remplacement), et un contrat est « actif » si et seulement si sa `date_rupture` est vide. Il n'existe **pas de clé étrangère** entre poste et contrat : on les rapproche par le couple (`personne_id`, `structure_id`).
- **Relation poste ↔ employeur ↔ contrat ↔ personne** : `structure_id` désigne l'employeur dans le référentiel des structures administratives (identité SIRET, [`main.structure_administrative`](main.structure_administrative.md)) ; `personne_id` désigne le conseiller dans [`main.personne`](main.personne.md) (reconnu par son identifiant national Conseiller numérique). La personne et la structure sont ensuite reliées par leurs contrats et par une affectation de type « structure d'emploi ».
- **Une ligne par combinaison idPoste × structure × conseiller** (`poste_ukey`, V004) : le fichier source est tabulaire (une ligne par conseiller affecté), la table en conserve la granularité plutôt que de n'en garder qu'une ligne par idPoste. La vue `min.postes_conseiller_numerique_synthese` reconstitue une ligne par (idPoste, structure) en privilégiant l'occupant sous contrat actif.
- **Bascule vers le référentiel des structures administratives** (V078, mai 2026) : la clé étrangère `structure_id` pointait initialement vers `main.structure` ; elle a été remappée vers `main.structure_administrative` (identité légale SIRET + antenne) lors de la refonte des structures.
- **États d'instruction séparés par enveloppe** (V008) : l'état unique de l'instruction a été scindé en `etat_instruction_v1` (lancement) et `etat_instruction_v2` (renouvellement), en cohérence avec les deux enveloppes de subvention décrites dans [`subventions-conseiller-numerique.md`](../regles/subventions-conseiller-numerique.md).

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-technique-id) | entier | oui (généré) | Identifiant technique, non stable entre deux chargements |
| [`poste_conum_id`](#idposte-poste_conum_id) | entier | oui | idPoste : identifiant national du poste |
| [`structure_id`](#structure-employeuse-structure_id) | entier | non | Structure employeuse |
| [`personne_id`](#conseiller-numérique-personne_id) | entier | non | Conseiller numérique associé à la ligne |
| [`typologie`](#typologie-du-poste-typologie) | texte | non | Type de poste : conseiller, coordinateur, dns |
| [`date_attribution`](#date-dattribution-date_attribution) | date | oui | Date d'attribution du poste |
| [`date_rendu_poste`](#date-de-rendu-du-poste-date_rendu_poste) | date | non | Date de restitution du poste |
| [`poste_renouvele`](#poste-renouvelé-poste_renouvele) | booléen | non | Poste reconduit dans le renouvellement |
| [`action_coselec`](#action-du-comité-de-sélection-action_coselec) | texte | non | Décision du comité de sélection |
| [`origine_transfert`](#origine-du-transfert-origine_transfert) | entier | non | Origine d'un poste transféré |
| [`etat`](#état-du-poste-etat) | texte | non | État du poste : vacant, occupé, rendu |
| [`etat_instruction_v1`](#état-dinstruction-v1-etat_instruction_v1) | texte | non | État d'instruction, enveloppe de lancement |
| [`etat_instruction_v2`](#état-dinstruction-v2-etat_instruction_v2) | texte | non | État d'instruction, enveloppe de renouvellement |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création de la ligne |
| [`updated_at`](#date-de-mise-à-jour-updated_at) | horodatage | non | Date de dernière écriture |

### **Identifiant technique** — `id`
- Type : entier · Remplissage : généré automatiquement
- Alimenté par : base de données

Identifiant interne de la ligne. La table étant vidée et rechargée avec remise à zéro de la numérotation à chaque exécution, cet identifiant **change d'un chargement à l'autre** : ne le stockez pas dans un système tiers. Il est référencé par [`main.subvention.poste_id`](main.subvention.md).

*Exemple : 1542*

### **idPoste\*** — `poste_conum_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : colonne `id_poste` du fichier de pilotage, `schema-idPoste.py` · Lien : référentiel national des postes Conseiller numérique

Identifiant du poste attribué par le dispositif Conseiller numérique, stable dans le temps. C'est la bonne clé pour désigner un poste durablement. Les lignes sans idPoste (ou avec la valeur 0) sont écartées à l'import. Un même idPoste peut porter plusieurs lignes (un conseiller par ligne), toujours rattachées à une seule structure employeuse dans les données observées.

*Exemple : 4321*

### **Structure employeuse** — `structure_id`
- Type : entier · Remplissage : facultatif
- Alimenté par : correspondance entre l'identifiant de structure du fichier de pilotage et `main.structure_administrative` · Lien : SIRENE (via la structure administrative)

Structure qui porte le poste et emploie le conseiller. Reste vide lorsque la structure du fichier n'a pas pu être retrouvée dans le référentiel des structures administratives (environ 25 lignes). Peut être repointée par MIN lors d'une fusion de structures en doublon.

*Exemple : 20871*

### **Conseiller numérique** — `personne_id`
- Type : entier · Remplissage : facultatif
- Alimenté par : correspondance entre l'identifiant national du conseiller (fichier de pilotage) et `main.personne`

Personne associée à cette ligne du poste. Renvoie vers une donnée à caractère personnel, non exposée publiquement. Vide lorsque le fichier ne mentionne aucun conseiller pour la ligne ou que la personne est inconnue de l'entrepôt. Attention : la présence d'une personne ne signifie pas qu'elle occupe actuellement le poste — on observe des lignes `vacant` ou `rendu` qui portent encore une personne (vraisemblablement l'ancien occupant *(sens à confirmer)*). Pour savoir si la personne est en poste, vérifiez l'existence d'un contrat non rompu dans [`main.contrat`](main.contrat.md).

*Exemple : 105230*

### **Typologie du poste** — `typologie`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `typologie` du fichier de pilotage (mise en minuscules ; toute autre valeur est ramenée à vide)

Nature du poste : conseiller numérique (`conum`) ou coordinateur de conseillers numériques (`coordo`). La valeur `dns` désigne une troisième catégorie de poste *(sens à confirmer)*.

Valeurs possibles : `conum` | `coordo` | `dns`
*Exemple : conum*

### **Date d'attribution\*** — `date_attribution`
- Type : date · Remplissage : obligatoire
- Alimenté par : colonne `date_attribution` du fichier de pilotage

Date à laquelle le poste a été attribué à la structure. Valeurs observées de 2021 à 2026.

*Exemple : 2021-06-15*

### **Date de rendu du poste** — `date_rendu_poste`
- Type : date · Remplissage : facultatif (obligatoire si `etat` = `rendu`)
- Alimenté par : colonne `date_rendu_de_poste` du fichier de pilotage

Date à laquelle la structure a restitué le poste au dispositif. Une contrainte impose cette date pour tout poste à l'état `rendu`.

*Exemple : 2024-03-31*

### **Poste renouvelé** — `poste_renouvele`
- Type : booléen · Remplissage : facultatif
- Alimenté par : colonne `poste_renouvelé` du fichier de pilotage (« oui » → vrai, toute autre valeur ou valeur vide → faux)

Indique si le poste a été reconduit lors du renouvellement du dispositif (enveloppe V2). En pratique jamais vide : l'absence d'information est enregistrée comme « faux ».

*Exemple : true*

### **Action du comité de sélection** — `action_coselec`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `action_coselec` du fichier de pilotage (mise en minuscules)

Nature de la décision du comité de sélection (COSELEC) du dispositif qui a donné lieu au poste : attribution lors du conventionnement initial, ajout d'un poste supplémentaire, ou transfert d'un poste depuis une autre structure.

Valeurs possibles : `conventionnement initial` | `ajout` | `transfert`
*Exemple : conventionnement initial*

### **Origine du transfert** — `origine_transfert`
- Type : entier · Remplissage : facultatif
- Alimenté par : colonne `origine_transfert` du fichier de pilotage

Référence de l'origine d'un poste transféré (structure ou poste d'origine) *(sens à confirmer)*. Colonne actuellement **jamais renseignée** dans la base, y compris pour les postes dont l'action est `transfert`.

*Exemple : 1288*

### **État du poste** — `etat`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `etat` du fichier de pilotage (mise en minuscules, « occupé » écrit sans accent)

Situation du poste pour la ligne considérée : `occupe` (un conseiller est en poste), `vacant` (poste financé sans titulaire), `rendu` (poste restitué par la structure, avec `date_rendu_poste`). Répartition indicative : ~3 800 lignes occupées, ~570 vacantes, ~4 450 rendues.

Valeurs possibles : `vacant` | `occupe` | `rendu`
*Exemple : occupe*

### **État d'instruction V1** — `etat_instruction_v1`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `etat_de_l'instruction_v1` du fichier de pilotage (mise en minuscules ; « convention "refusée" » → `refusée`, « convention bloquée » → `bloquée`)

Avancement du dossier de conventionnement de la première enveloppe de financement (lancement du dispositif, DGCL). La liste n'est pas contrainte en base ; la valeur `0`, observée sur quelques lignes, est un artefact du fichier source.

Valeurs possibles (observées) : `clôture du dossier de conventionnement phase 1` | `accepté` | `classé sans suite` | `sortie de dispositif` | `dns` | `cas particulier` | `en attente de signature sa` | `convention prête à envoyer` | `0`
*Exemple : accepté*

### **État d'instruction V2** — `etat_instruction_v2`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `etat_de_l'instruction_v2` du fichier de pilotage (mêmes normalisations que V1)

Avancement du dossier de conventionnement de l'enveloppe de renouvellement (DITP / DGE). Liste non contrainte en base ; les libellés sont repris tels quels du fichier source, y compris leurs coquilles.

Valeurs possibles (observées) : `accepté` | `sortie de dispositif` | `cloture v2 36 mois` | `refusée` | `liquidation judicaire` | `dns` | `cas particulier` | `classé sans suite` | `en attente de documents` | `en attente de signature sa` | `en attente de signature bdt`
*Exemple : accepté*

### **Date de création** — `created_at`
- Type : horodatage · Remplissage : automatique · Défaut : heure courante

Date d'insertion de la ligne. La table étant rechargée intégralement, elle correspond à la date du dernier chargement, pas à la date de création du poste (voir `date_attribution`).

*Exemple : 2026-10-08 08:28:51*

### **Date de mise à jour** — `updated_at`
- Type : horodatage · Remplissage : automatique

Positionnée automatiquement à chaque insertion et modification de la ligne. Une valeur postérieure au chargement signale une modification ultérieure (par exemple un repointage de structure par MIN).

*Exemple : 2026-10-08 08:28:51*
