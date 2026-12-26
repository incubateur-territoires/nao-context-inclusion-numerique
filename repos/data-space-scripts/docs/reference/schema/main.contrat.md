# `main.contrat` — Contrats de travail des conseillers numériques

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne de `main.contrat` représente un **contrat de travail** liant un conseiller numérique à sa structure employeuse dans le cadre du dispositif Conseiller numérique France Services : type de contrat, date de début, fin prévue et, le cas échéant, date de rupture.

La table est alimentée exclusivement par le DAG `schema-idPoste.py`, à partir du fichier de pilotage national du dispositif (tableau de pilotage CoNum), toutes les deux semaines. Elle est la **source de vérité de l'activité** d'un conseiller dans une structure : l'entrepôt en déduit les affectations actives (lien « structure d'emploi » entre une personne et une structure). Elle est lue par l'application MIN (vue `min.postes_conseiller_numerique_synthese` : nombre de contrats en cours, date de fin du dernier contrat).

## Identité et clés
- Clé primaire : `id` (entier généré automatiquement)
- Clés uniques : aucune
- Clés étrangères :
  - `personne_id` → `main.personne.id` (conseiller numérique)
  - `structure_id` → `main.structure_administrative.id` (structure employeuse, depuis V079)
- Contrainte de contrôle : `type` ∈ {`CDD`, `CDI`, `CDP`, `PEC`}
- Volumétrie indicative : ~6 200 contrats concernant ~5 800 personnes, dont ~2 500 non rompus (base dev au 2026-10-22)

## Cycle de vie
La table est **intégralement rechargée** à chaque exécution du DAG `schema-idPoste.py` : vidée (avec remise à zéro de la numérotation des `id`) puis remplie à partir du fichier de pilotage. L'`id` n'est donc pas stable d'un chargement à l'autre. Une ligne du fichier n'est chargée que si la personne et la structure employeuse ont toutes deux été retrouvées dans l'entrepôt.

Avant le rechargement, une **garde de volume** compare le nombre de contrats (total et non rompus) du fichier reçu à celui de la base : si la baisse dépasse un seuil (5 % par défaut), le run est bloqué et la base reste inchangée, afin qu'un export partiel ne fasse pas disparaître des contrats.

**Règle d'activité** : un contrat est **actif si et seulement si `date_rupture` est vide**. La date de fin prévue (`date_fin`) ne sert **pas** à déterminer l'activité (consigne métier du 2026-09-14) : de nombreux contrats non rompus ont une fin prévue déjà dépassée (renouvellement ou prolongation non encore reportés dans le fichier, par exemple). Après le chargement des contrats, le DAG recalcule les affectations « structure d'emploi » : une affectation conseiller ↔ structure est active s'il existe au moins un contrat actif pour ce couple. Voir [`docs/reference/sources/conseillers-numeriques.md`](../sources/conseillers-numeriques.md) et [`docs/reference/regles/cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md).

L'application MIN dispose d'un droit de mise à jour sur cette table pour repointer `structure_id` lors de la fusion de structures en doublon (V113).

## Choix de conception
- **Contrat ≠ poste** : le poste ([`main.poste`](main.poste.md)) est la place financée par l'État, identifiée par son idPoste ; le contrat est l'engagement de travail entre une personne et la structure. Un poste voit se succéder plusieurs contrats ; un contrat n'est pas rattaché à un idPoste. Le rapprochement se fait par le couple (`personne_id`, `structure_id`), sans clé étrangère directe.
- **Activité portée par la seule rupture** : `date_rupture IS NULL` est l'unique critère d'activité (consigne du 2026-09-14). La fin prévue est une information contractuelle, pas un état.
- **Employeur dans le référentiel administratif** (V079, mai 2026) : `structure_id` pointe vers [`main.structure_administrative`](main.structure_administrative.md) (identité SIRET + antenne), comme `main.poste`, pour que contrats et postes désignent le même employeur.
- **Rechargement complet plutôt que fusion** : la source ne fournit pas d'identifiant de contrat ; un rechargement intégral, protégé par la garde de volume, évite d'accumuler des contrats obsolètes.
- **Types de contrat normalisés** (V004) : les libellés libres du fichier source (« CDD 24 mois », « contrat de projet », « PEC 18 mois »…) sont ramenés à quatre codes ; un libellé non reconnu donne une valeur vide.

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-technique-id) | entier | oui (généré) | Identifiant technique, non stable entre deux chargements |
| [`personne_id`](#conseiller-numérique-personne_id) | entier | oui | Conseiller numérique titulaire du contrat |
| [`structure_id`](#structure-employeuse-structure_id) | entier | non | Structure employeuse |
| [`type`](#type-de-contrat-type) | texte | non | Type de contrat |
| [`date_debut`](#date-de-début-date_debut) | date | non | Date de début du contrat |
| [`date_fin`](#date-de-fin-prévue-date_fin) | date | non | Date de fin prévue |
| [`date_rupture`](#date-de-rupture-date_rupture) | date | non | Date de rupture anticipée (vide = contrat actif) |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création de la ligne |
| [`updated_at`](#date-de-mise-à-jour-updated_at) | horodatage | non | Date de dernière écriture |

### **Identifiant technique** — `id`
- Type : entier · Remplissage : généré automatiquement
- Alimenté par : base de données

Identifiant interne du contrat, renuméroté à chaque rechargement : ne le conservez pas dans un système tiers.

*Exemple : 3021*

### **Conseiller numérique\*** — `personne_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : correspondance entre l'identifiant national du conseiller (fichier de pilotage) et [`main.personne`](main.personne.md)

Personne titulaire du contrat. Renvoie vers une donnée à caractère personnel, non exposée publiquement. Une même personne peut avoir plusieurs contrats (successifs ou auprès de structures différentes).

*Exemple : 105230*

### **Structure employeuse** — `structure_id`
- Type : entier · Remplissage : facultatif en base, toujours renseigné en pratique
- Alimenté par : correspondance entre l'identifiant de structure du fichier de pilotage et `main.structure_administrative` · Lien : SIRENE (via la structure administrative)

Employeur du conseiller. Le chargement écarte les contrats dont la structure n'est pas retrouvée : la colonne est donc renseignée sur toutes les lignes observées.

*Exemple : 20871*

### **Type de contrat** — `type`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `type_ct` du fichier de pilotage, normalisée

Nature du contrat de travail : `CDD` (contrat à durée déterminée), `CDI` (contrat à durée indéterminée), `CDP` (contrat de projet), `PEC` (Parcours emploi compétences, contrat aidé). Vide lorsque le libellé source est absent ou non reconnu (~940 contrats).

Valeurs possibles : `CDD` | `CDI` | `CDP` | `PEC`
*Exemple : CDD*

### **Date de début** — `date_debut`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne `date_debut_contrat` du fichier de pilotage (« non renseignée » → vide)

Date de prise d'effet du contrat. Valeurs observées de fin 2020 à fin 2026 (une date future correspond à un contrat signé mais pas encore commencé).

*Exemple : 2023-09-01*

### **Date de fin prévue** — `date_fin`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne `date_fin_contrat` du fichier de pilotage (« non renseignée » → vide)

Échéance prévue du contrat (vide pour un CDI ou si l'information est absente). **Cette date ne détermine pas si le contrat est actif** : un contrat dont la fin prévue est passée mais qui n'a pas de date de rupture reste considéré comme actif.

*Exemple : 2025-08-31*

### **Date de rupture** — `date_rupture`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne `date_rupture` du fichier de pilotage (la valeur technique « 1900-01-00 » est traitée comme vide)

Date de fin anticipée du contrat (démission, licenciement, fin de poste…). **Vide = contrat actif** ; renseignée = contrat terminé. C'est le seul critère d'activité retenu par l'entrepôt. Quelques lignes ont une date de rupture antérieure à la date de début (incohérence du fichier source).

*Exemple : 2024-02-15*

### **Date de création** — `created_at`
- Type : horodatage · Remplissage : automatique · Défaut : heure courante

Date d'insertion de la ligne, c'est-à-dire du dernier rechargement de la table.

*Exemple : 2026-10-08 08:20:12*

### **Date de mise à jour** — `updated_at`
- Type : horodatage · Remplissage : automatique

Positionnée automatiquement à chaque insertion et modification de la ligne.

*Exemple : 2026-10-08 08:20:12*
