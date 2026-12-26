# `main.formation` — Formations des conseillers numériques

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne de `main.formation` décrit la **formation initiale suivie par un conseiller numérique** dans le cadre du dispositif Conseiller numérique France Services : certification visée, parcours (durée) défini après positionnement, marché et lot de formation, lieu, dates, obtention de certifications complémentaires et statut de sortie de formation.

La table est alimentée exclusivement par le DAG `schema-idPoste.py`, à partir du fichier de pilotage national du dispositif (tableau de pilotage CoNum), toutes les deux semaines. Elle est lue par l'application MIN (indicateurs de niveau de formation des médiateurs). Les informations de formation sont rattachées à une personne et constituent des **données à caractère personnel**, non exposées publiquement ; seules des statistiques agrégées en sont diffusées.

## Identité et clés
- Clé primaire : `id` (entier généré automatiquement)
- Clés uniques : aucune en base (une seule formation par personne en pratique, voir ci-dessous)
- Clés étrangères : `personne_id` → `main.personne.id` (suppression et mise à jour en cascade)
- Contraintes de contrôle : `label` ∈ {`CCP1`, `CCP2`, `CCP2 & CCP3`} ; `parcours` ∈ {`70h`, `105h`, `175h`, `280h`, `315h`, `350h`, `420h`}
- Volumétrie indicative : ~5 800 lignes, une par personne (base dev au 2026-10-22)

## Cycle de vie
La table est **intégralement rechargée** à chaque exécution du DAG `schema-idPoste.py` : vidée (avec remise à zéro de la numérotation des `id`) puis remplie à partir du fichier de pilotage. L'import ne retient **qu'une ligne par conseiller** (la première rencontrée dans le fichier) et écarte les conseillers inconnus de l'entrepôt. La suppression d'une personne dans [`main.personne`](main.personne.md) (par exemple lors de la fusion de doublons) supprime ses formations ; le rechargement suivant les recrée sur la personne conservée.

## Choix de conception
- **Formation rattachée à la personne, pas au poste ni au contrat** : la formation initiale qualifie le conseiller lui-même et le suit d'une structure à l'autre ; elle est donc liée à `main.personne` et non à [`main.poste`](main.poste.md) ou [`main.contrat`](main.contrat.md).
- **Une ligne par personne** : le fichier source répète la formation sur chaque ligne d'affectation d'un même conseiller ; l'import n'en garde qu'une. Une éventuelle seconde formation n'est pas conservée.
- **Listes fermées contrôlées en base** (V004) : certification et parcours sont contraints à des valeurs connues pour fiabiliser les statistiques ; toute valeur hors liste ferait échouer le chargement.
- **Rechargement complet** : comme les autres tables du dispositif, la formation reflète le dernier fichier de pilotage, sans historisation.

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-technique-id) | entier | oui (généré) | Identifiant technique |
| [`personne_id`](#conseiller-numérique-personne_id) | entier | oui | Conseiller numérique formé |
| [`label`](#certification-visée-label) | texte | non | Certification visée (blocs du titre professionnel) |
| [`parcours`](#parcours-de-formation-parcours) | texte | non | Durée du parcours de formation |
| [`lot`](#lot-de-formation-lot) | entier | non | Lot du marché de formation |
| [`marche_formation`](#marché-de-formation-marche_formation) | texte | non | Marché de formation |
| [`lieu`](#lieu-de-formation-lieu) | texte | non | Ville de formation |
| [`date_debut`](#date-de-début-date_debut) | date | non | Date de début de formation |
| [`date_fin`](#date-de-fin-date_fin) | date | non | Date de fin de formation |
| [`pix`](#certification-pix-pix) | booléen | non | Certification Pix |
| [`remn`](#titre-remn-remn) | booléen | non | Titre professionnel REMN |
| [`observations`](#statut-de-sortie-de-formation-observations) | texte | non | Statut de sortie de formation |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création de la ligne |
| [`updated_at`](#date-de-mise-à-jour-updated_at) | horodatage | non | Date de dernière écriture |

### **Identifiant technique** — `id`
- Type : entier · Remplissage : généré automatiquement
- Alimenté par : base de données

Identifiant interne, renuméroté à chaque rechargement.

*Exemple : 812*

### **Conseiller numérique\*** — `personne_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : correspondance entre l'identifiant national du conseiller (fichier de pilotage) et `main.personne`

Personne ayant suivi la formation. Donnée à caractère personnel, non exposée publiquement.

*Exemple : 105230*

### **Certification visée** — `label`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `formation` du fichier de pilotage (la valeur « 0 » est traitée comme vide)

Certificat(s) de compétences professionnelles (CCP) préparé(s) pendant la formation. Les CCP sont les blocs du titre professionnel « Responsable d'espace de médiation numérique » ; le CCP1 correspond au socle de la formation des conseillers numériques. Vide pour ~800 personnes.

Valeurs possibles : `CCP1` | `CCP2` | `CCP2 & CCP3`
*Exemple : CCP1*

### **Parcours de formation** — `parcours`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `parcours` du fichier de pilotage (mise en minuscules)

Durée du parcours attribué après un test de positionnement. Le commentaire d'origine en base cite trois niveaux — débutant (315 h), intermédiaire (175 h), avancé (70 h) — mais quatre autres durées sont autorisées et observées (105 h, 280 h, 350 h, 420 h), correspondant vraisemblablement à des parcours combinant plusieurs certifications *(sens à confirmer)*.

Valeurs possibles : `70h` | `105h` | `175h` | `280h` | `315h` | `350h` | `420h`
*Exemple : 350h*

### **Lot de formation** — `lot`
- Type : entier · Remplissage : facultatif
- Alimenté par : colonne `lot` du fichier de pilotage

Numéro du lot du marché de formation dont relève le conseiller (découpage du marché, par exemple géographique *(sens à confirmer)*).

Valeurs possibles (observées) : `1` | `2` | `3` | `4` | `5` | `6`
*Exemple : 4*

### **Marché de formation** — `marche_formation`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `marché_de_formation` du fichier de pilotage (mise en minuscules)

Marché public de formation dans le cadre duquel la formation a été dispensée.

Valeurs possibles (observées) : `marché 1` | `marché 2`
*Exemple : marché 1*

### **Lieu de formation** — `lieu`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `lieu` du fichier de pilotage, normalisée (mention « Session N » retirée, graphies de villes corrigées)

Ville où s'est déroulée la formation (environ 140 lieux distincts). Ce n'est pas une adresse et ce champ n'est pas géocodé.

*Exemple : Clermont-Ferrand*

### **Date de début** — `date_debut`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne `date_de_départ` du fichier de pilotage

Date d'entrée en formation (observée de 2021 à 2026).

*Exemple : 2022-03-07*

### **Date de fin** — `date_fin`
- Type : date · Remplissage : facultatif
- Alimenté par : colonne `date_de_fin` du fichier de pilotage

Date de fin de la formation.

*Exemple : 2022-06-24*

### **Certification Pix** — `pix`
- Type : booléen · Remplissage : facultatif (vrai ou faux en pratique)
- Alimenté par : colonne `pix` du fichier de pilotage (« oui » → vrai, sinon faux)

Indique l'obtention (ou le passage *(sens à confirmer)*) de la certification Pix des compétences numériques. L'absence d'information est enregistrée comme « faux ».

*Exemple : true*

### **Titre REMN** — `remn`
- Type : booléen · Remplissage : facultatif (vrai ou faux en pratique)
- Alimenté par : colonne `remn` du fichier de pilotage (« oui » → vrai, sinon faux)

Indicateur lié au titre professionnel « Responsable d'espace de médiation numérique » (REMN) — obtention du titre complet ou inscription au parcours *(sens à confirmer)*. L'absence d'information est enregistrée comme « faux ».

*Exemple : false*

### **Statut de sortie de formation** — `observations`
- Type : texte · Remplissage : facultatif
- Alimenté par : colonne `statut_formation_conum` du fichier de pilotage (mise en minuscules)

Issue de la formation pour le conseiller. Malgré son nom, la colonne contient une liste fermée de statuts et non des remarques libres.

Valeurs possibles (observées) : `sorti de formation` | `démission avant fin de formation` | `dispensé de formation` | `abandon formation`
*Exemple : sorti de formation*

### **Date de création** — `created_at`
- Type : horodatage · Remplissage : automatique · Défaut : heure courante

Date d'insertion de la ligne, c'est-à-dire du dernier rechargement de la table.

*Exemple : 2026-10-08 08:31:02*

### **Date de mise à jour** — `updated_at`
- Type : horodatage · Remplissage : automatique

Positionnée automatiquement à chaque insertion et modification de la ligne.

*Exemple : 2026-10-08 08:31:02*
