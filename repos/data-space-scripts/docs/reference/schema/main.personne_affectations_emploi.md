# `main.personne_affectations_emploi` — Relations d'emploi (employeur ↔ employé)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne exprime qu'**une personne est (ou a été) employée par une structure administrative**, selon une source donnée. Exemple : une conseillère numérique salariée d'une commune, un aidant habilité au titre d'un centre communal d'action sociale. La table répond à la question « qui travaille pour quel employeur ? », distincte de la question « qui intervient dans quel lieu ? » traitée par [`main.personne_affectations_lieu`](main.personne_affectations_lieu.md).

Elle est alimentée par trois écrivains, chacun propriétaire de ses lignes : le fichier des postes de conseillers numériques (`schema-idPoste.py`), l'import Aidants Connect (`aidants-connect-dag.py`) et l'application Coop (écriture directe depuis août 2026). Elle est lue par MIN (vue `min.personne_enrichie` : « en poste », « conseiller numérique », « aidant »), par la règle de visibilité de la carte ([`main.personne_visibilite_carto`](main.personne_visibilite_carto.md)), par [`api.aidants_connect`](api.aidants_connect.md) et par l'agent Nao.

Elle succède, pour la partie emploi, à l'ancienne table `main.personne_affectations` (refonte 2026, V071).

## Identité et clés
- Clé primaire : `id`
- Clés uniques : `(personne_id, structure_administrative_id, source)` (index unique `personne_affectations_emploi_ukey`)
- Clés étrangères : `personne_id` → `main.personne.id` ; `structure_administrative_id` → `main.structure_administrative.id`
- Volumétrie indicative : ~33 000 lignes, dont ~20 000 actives, concernant ~26 000 personnes (base dev au 2026-10-22)

## Cycle de vie
**Naissance.** Une ligne naît la première fois qu'une source déclare le lien entre une personne et un employeur. Le grain est « une personne × un employeur × une source » : si deux sources déclarent le même emploi, il y a deux lignes, chacune sous la responsabilité de sa source.

**Mise à jour.** Seul l'état `est_active` évolue, selon la règle propre à chaque source :
- `idposte` : recalculé à chaque import à partir des contrats CoNum — l'emploi est actif s'il existe au moins un contrat sans date de rupture avec cet employeur (le contrat est actif tant qu'il n'est pas rompu ; la date de fin prévue n'est pas prise en compte) ;
- `aidants-connect` : recopie l'état actif ou inactif de l'habilitation dans Aidants Connect ;
- `coop` : posé par l'application Coop au fil des déclarations d'emploi du médiateur.

**Suppression.** Les lignes ne sont jamais supprimées par les flux courants : un emploi terminé passe à `est_active = false` et reste comme historique. Seule une fusion de personnes ou de structures déplace (re-pointe) les lignes vers la fiche gagnante.

Une source ne peut pas éteindre l'emploi déclaré par une autre : un conseiller numérique dont le contrat est rompu reste « actif » au titre de la Coop tant que celle-ci n'a pas clos l'emploi. Voir [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) § 3.4 et § 3.6, et [`regles-survivance.md`](../regles/regles-survivance.md#affectations-qui-travaille-où).

## Choix de conception
- **Deux tables plutôt qu'un type** : emploi (personne ↔ structure administrative) et présence en lieu (personne ↔ lieu d'inclusion) sont séparés, au lieu d'une table unique à discriminant `type` (V071, décision Q8 de la refonte).
- **Une ligne par source** : la source fait partie de la clé unique ; chaque écrivain possède ses lignes, il n'y a donc pas de conflit d'écriture, l'arbitrage se fait à la lecture (V071, modèle repris de V042).
- **État booléen plutôt que date de suppression** : `est_active` remplace l'ancienne colonne de suppression datée (modèle V043).
- **Pas d'historique de dates d'emploi** : la table ne porte pas de date de début ni de fin d'emploi ; pour les conseillers numériques, les dates sont dans [`main.contrat`](main.contrat.md).

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-id) | entier | oui | Identifiant technique |
| [`personne_id`](#personne-personne_id) | entier | oui | Personne employée |
| [`structure_administrative_id`](#employeur-structure_administrative_id) | entier | oui | Employeur |
| [`source`](#source-source) | texte | oui | Source ayant déclaré l'emploi |
| [`est_active`](#emploi-en-cours-est_active) | booléen | oui (défaut `true`) | Emploi en cours |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création de la ligne |
| [`updated_at`](#date-de-dernière-modification-updated_at) | horodatage | non | Date de dernière modification |

### **Identifiant\*** — `id`
- Type : entier (généré automatiquement) · Remplissage : obligatoire
- Alimenté par : base de données · Lien : —

Identifiant technique de la relation d'emploi, sans signification métier. La clé fonctionnelle est le triplet personne × employeur × source.
*Exemple : 20481*

### **Personne\*** — `personne_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : écrivain de la source · Lien : [`main.personne.id`](main.personne.md)

Personne employée. Chaque source retrouve la personne par son propre identifiant (identifiant officiel du conseiller numérique pour le fichier CoNum, identifiant d'aidant pour Aidants Connect, compte Coop pour la Coop). La personne elle-même porte des données à caractère personnel ; ce champ n'en contient pas directement.
*Exemple : 12345*

### **Employeur\*** — `structure_administrative_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : écrivain de la source · Lien : `main.structure_administrative.id` (entité juridique identifiée par son SIRET, alignée sur le répertoire SIRENE)

Structure administrative employeuse (collectivité, association, établissement public…). Il s'agit de l'entité juridique, pas du lieu physique où la personne exerce.
*Exemple : 5678*

### **Source\*** — `source`
- Type : texte (liste fermée, contrainte de contrôle) · Remplissage : obligatoire
- Alimenté par : écrivain · Lien : —

Source ayant déclaré la relation d'emploi :
- `idposte` : fichier des postes et contrats du dispositif Conseiller numérique ;
- `aidants-connect` : habilitation dans Aidants Connect ;
- `coop` : emploi déclaré par le médiateur dans la Coop ;
- `min` : création depuis Mon Inclusion Numérique (valeur autorisée, aucune ligne observée à ce jour).

La source détermine les lectures métier : dans MIN, « conseiller numérique en poste » signifie emploi `idposte` actif, « aidant » emploi `aidants-connect` actif ; sur la carte, un conseiller numérique n'est affiché que s'il a un emploi actif d'une autre source qu'`aidants-connect`.

Valeurs possibles : `idposte` | `aidants-connect` | `coop` | `min`
*Exemple : idposte*

### **Emploi en cours\*** — `est_active`
- Type : booléen · Remplissage : obligatoire · Défaut : `true`
- Alimenté par : écrivain de la source (règle propre à chacune, voir Cycle de vie) · Lien : —

`true` si la personne est en poste chez cet employeur selon la source ; `false` si la relation est terminée et conservée comme historique. Les trois sources ne partagent pas la même définition de l'activité : contrat non rompu pour `idposte`, habilitation active pour `aidants-connect`, emploi déclaré non clos pour `coop`.

Valeurs possibles : `true` | `false`
*Exemple : true*

### Date de création — `created_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif · Défaut : heure courante
- Alimenté par : base de données · Lien : —

Date d'insertion de la ligne dans l'entrepôt ; ce n'est pas la date d'embauche. Les lignes reprises lors de la refonte de mai 2026 portent la date de cette reprise.
*Exemple : 2026-05-22 10:04:00*

### Date de dernière modification — `updated_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : base de données (déclencheur à chaque mise à jour) · Lien : —

Date de la dernière modification **effective** de la ligne (elle n'avance pas si une écriture ne change aucune valeur, V059), en pratique le dernier changement d'état `est_active` ou un re-pointage après fusion. Vide si la ligne n'a jamais été modifiée depuis sa création.
*Exemple : 2026-10-16 03:12:45*
