# `main.adresse` — Adresses normalisées

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle

Une ligne de `main.adresse` représente **une adresse postale normalisée**, alignée autant que possible sur la [Base Adresse Nationale (BAN)](https://adresse.data.gouv.fr/), avec sa position géographique. La table est **mutualisée** : une même adresse peut être partagée par plusieurs lieux d'inclusion ([`main.lieu_inclusion`](main.lieu_inclusion.md)) et par des structures administratives ([`main.structure_administrative`](main.structure_administrative.md)), qui y pointent toutes deux par `adresse_id`.

Elle est alimentée par les flux qui créent des lieux ou des structures : le fichier national de la cartographie (`carto-dag-import.py`), Aidants Connect (`aidants-connect-dag.py`), le fichier des postes de conseillers numériques (`schema-idPoste.py`), la double écriture de l'application Coop (via une fonction de résolution d'adresse fournie par l'entrepôt) et l'application MIN. Elle est lue par la cartographie nationale ([`api.carto`](api.carto.md) publie l'adresse et les coordonnées du lieu), l'export open data et l'agent Nao (`llm.adresse`).

Le géocodage (interrogation de la BAN via le service de géocodage de l'IGN) est décrit dans [`enrichissement-sirene-ban.md`](../sources/enrichissement-sirene-ban.md).

## Identité et clés

- Clé primaire : `id` (entier attribué automatiquement)
- Clés uniques :
  - `code_ban` (contrainte `adresse_code_ban_ukey`) ;
  - clé naturelle (index unique `adresse_ukey`, V067) : `code_postal`, `nom_commune`, `nom_voie`, numéro (`numero_voie`, absent compté comme 0), `repetition` (absente comptée comme chaîne vide) ; les valeurs absentes sont considérées comme égales entre elles.
- Clés étrangères : aucune sortante. Entrantes : `main.lieu_inclusion.adresse_id` et `main.structure_administrative.adresse_id` → `main.adresse.id`.
- Volumétrie indicative : ~46 300 lignes (base dev au 2026-10-22), dont ~21 500 utilisées par un lieu, ~10 000 par une structure administrative et ~18 400 utilisées par aucun des deux.

## Cycle de vie

**Naissance.** Une adresse est créée à la volée par l'écrivain qui en a besoin, en « trouver ou créer » : si une adresse de même clé naturelle existe déjà, elle est réutilisée (insertion ignorée ou complétée), sinon elle est insérée. La double écriture Coop passe en priorité par la clé d'interopérabilité BAN (`clef_interop`) avant la clé naturelle.

**Mise à jour.** Les écrivains complètent une adresse existante sans écraser ses valeurs : par exemple, le flux des postes de conseillers numériques ne renseigne `code_ban`, `clef_interop` ou la géométrie que s'ils sont encore vides. `updated_at` est posé automatiquement par la base à chaque insertion et mise à jour.

**Disparition.** Aucun flux ne supprime d'adresse. Une adresse qui n'est plus référencée reste en table (adresses « orphelines », ~18 400 aujourd'hui, en partie héritées de l'ancien modèle des structures et de géocodages retombés sur le centre de la commune). Les doublons ont été nettoyés en mai 2026 avant le durcissement de la clé naturelle (V067).

## Choix de conception

- **Une adresse partagée, pas une adresse par lieu** : l'adresse est une entité à part entière, référencée par les lieux et les structures. Les éléments propres à un occupant (bâtiment, étage) ne sont pas stockés ici mais dans `main.lieu_inclusion.complement_adresse`.
- **Alignement sur la BAN** : quand le géocodage aboutit, l'adresse porte les identifiants BAN (`clef_interop`, `code_ban`) et les libellés normalisés renvoyés par le géocodeur. Ces identifiants permettent un rapprochement fiable avec d'autres jeux de données publics.
- **Clé naturelle stricte** (V067) : deux adresses ne peuvent pas avoir le même code postal, la même commune, la même voie, le même numéro et la même répétition, y compris quand certains de ces éléments sont absents (« adresses pauvres », par exemple sans nom de voie). Cela évite les doublons créés par un géocodage retombé sur le centre de la commune.
- **Numéro et répétition séparés** : le numéro est un entier court (`numero_voie`, de 0 à 32 767) et l'indice de répétition (`bis`, `ter`…) est rangé à part (`repetition`), conformément au modèle de la BAN. Un « 21 bis » s'écrit donc `numero_voie = 21`, `repetition = 'bis'`. Les adresses dont le premier nombre dépasse 32 767 (typiquement un code postal collé en tête) ne sont pas découpées : le numéro reste vide.
- **Géométrie en WGS84** : la position est un point en coordonnées longitude/latitude WGS84 (système EPSG:4326, celui du GPS et de la BAN), indexé spatialement, ce qui permet les calculs de distance (par exemple pour l'appariement des lieux) et l'export GeoJSON.
- **Score de géocodage non conservé** : le géocodeur renvoie un score de confiance (0 à 1, seuil de validité par défaut 0,5). Il est conservé dans le cache de géocodage de l'entrepôt (`staging.geocodage__cache`), mais **pas dans `main.adresse`** : une adresse en base ne dit donc pas, à elle seule, si elle provient d'un géocodage fiable.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-de-ladresse-id) | entier | oui (automatique) | Identifiant de l'adresse |
| [`geom`](#position-géographique-geom) | géométrie (point WGS84) | non | Position géographique |
| [`clef_interop`](#clé-dinteropérabilité-ban-clef_interop) | texte | non | Clé d'interopérabilité BAN |
| [`code_ban`](#identifiant-ban-code_ban) | identifiant (UUID) | non | Identifiant BAN de l'adresse |
| [`code_postal`](#code-postal-code_postal) | texte | oui | Code postal |
| [`code_insee`](#code-insee-de-la-commune-code_insee) | texte | oui | Code officiel géographique de la commune |
| [`nom_commune`](#nom-de-la-commune-nom_commune) | texte | oui | Nom de la commune |
| [`nom_voie`](#nom-de-la-voie-nom_voie) | texte | non | Nom de la voie |
| [`repetition`](#indice-de-répétition-repetition) | texte | non | Indice de répétition (bis, ter…) |
| [`numero_voie`](#numéro-dans-la-voie-numero_voie) | entier court | non | Numéro dans la voie |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création |
| [`updated_at`](#date-de-dernière-modification-updated_at) | horodatage | non | Date de dernière modification |
| [`departement`](#code-département-departement) | texte | calculé | Code du département |

### **Identifiant de l'adresse\*** — `id`
- Type : entier · Remplissage : obligatoire, attribué automatiquement par la base
- Alimenté par : la base à l'insertion · Lien : aucun référentiel externe

Identifiant interne, référencé par `adresse_id` dans les lieux et les structures.

*Exemple : `91022`*

### Position géographique — `geom`
- Type : géométrie (point WGS84, EPSG:4326) · Remplissage : facultatif (~1 300 adresses sans position)
- Alimenté par : géocodage BAN/IGN ou coordonnées transmises par la source (fichier national, Coop) · Lien : BAN ; champs `latitude` et `longitude` du standard LaMednum

Point exprimé en longitude puis latitude. `api.carto` et l'open data en extraient la `latitude` et la `longitude` des lieux. Pour les lieux de la cartographie, la position est celle fournie par le fichier national, pas nécessairement celle de la BAN.

*Exemple : `POINT(2.3522 48.8566)`*

### Clé d'interopérabilité BAN — `clef_interop`
- Type : texte · Remplissage : facultatif (~30 200 adresses renseignées)
- Alimenté par : géocodage BAN (Aidants Connect, postes de conseillers numériques), Coop · Lien : BAN, [clé d'interopérabilité des adresses](https://doc.adresse.data.gouv.fr/) ; champ `cle_interop` du standard Base Adresse Locale

Identifiant lisible d'une adresse dans la BAN, de la forme `<code INSEE>_<code de voie>_<numéro>[_<répétition>]`. C'est la clé utilisée en priorité pour retrouver une adresse existante lors d'une écriture de la Coop. Selon la précision du géocodage, la clé peut s'arrêter à la voie (`<code INSEE>_<code de voie>`) ou à la commune (`<code INSEE>`). Les adresses créées depuis le fichier national de la cartographie n'en portent pas : ce fichier ne la fournit pas.

*Exemple : `75111_1234_00021` ou `75111_1234_00021_bis`*

### Identifiant BAN — `code_ban`
- Type : identifiant (UUID) · Remplissage : facultatif (~19 800 adresses renseignées) · Unique
- Alimenté par : géocodage BAN (Aidants Connect, postes de conseillers numériques) · Lien : BAN (identifiant unique d'adresse)

Identifiant pérenne de l'adresse dans la BAN. Unique dans la table : une même adresse BAN ne peut être portée que par une ligne.

*Exemple : `3f1b2c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d`*

### **Code postal\*** — `code_postal`
- Type : texte (5 caractères) · Remplissage : obligatoire
- Alimenté par : source ou géocodeur · Lien : champ `code_postal` du standard LaMednum ; BAN

Élément de la clé naturelle. Une poignée de lignes historiques portent un code postal vide ou à 4 chiffres (zéro initial perdu).

*Exemple : `75011`*

### **Code INSEE de la commune\*** — `code_insee`
- Type : texte (5 caractères) · Remplissage : obligatoire
- Alimenté par : source ou géocodeur · Lien : Code officiel géographique (INSEE) ; champ `code_insee` du standard LaMednum

Code de la commune au sens de l'INSEE (différent du code postal). Sert au calcul du département et au rapprochement par commune (appariement des lieux, zonages).

*Exemple : `75111`*

### **Nom de la commune\*** — `nom_commune`
- Type : texte · Remplissage : obligatoire
- Alimenté par : source ou géocodeur · Lien : champ `commune` du standard LaMednum

Élément de la clé naturelle : deux graphies différentes d'une même commune produisent deux adresses distinctes.

*Exemple : Ville-Exemple*

### Nom de la voie — `nom_voie`
- Type : texte · Remplissage : facultatif (~900 adresses sans voie)
- Alimenté par : source ou géocodeur · Lien : champ `adresse` du standard LaMednum (partie voie) ; BAN

Libellé de la voie, sans le numéro. Pour les adresses venues du fichier national ou de la Coop, le numéro est retiré du libellé saisi et la voie est mise en capitales initiales. Une adresse sans voie correspond en général à un lieu-dit ou à un géocodage au niveau de la commune.

*Exemple : Rue de la République*

### Indice de répétition — `repetition`
- Type : texte · Remplissage : facultatif
- Alimenté par : géocodeur ou source · Lien : BAN (indice de répétition)

Complément du numéro : `bis`, `ter`, `quater`… Élément de la clé naturelle, une valeur absente y est traitée comme une chaîne vide. ⚠️ Les valeurs ne sont pas homogènes : on trouve à la fois des valeurs absentes et des chaînes vides (les adresses issues du fichier national et de la Coop sont créées avec une chaîne vide, l'indice n'étant pas extrait du libellé), ainsi que des formes longues (`bis`, `ter`, `quater`) et courtes (`b`, `t`, `a`…) de casse variable.

Valeurs observées : vide | `bis` | `ter` | `quater` | `b` | `t` | `a` | `c` | `d` | `q` | `i` (et variantes en majuscule)
*Exemple : `bis`*

### Numéro dans la voie — `numero_voie`
- Type : entier court (0 à 32 767) · Remplissage : facultatif (~16 000 adresses sans numéro)
- Alimenté par : géocodeur ou découpage du libellé d'adresse · Lien : BAN (numéro)

Numéro seul, sans indice de répétition. Élément de la clé naturelle, un numéro absent y est traité comme 0.

*Exemple : `21`*

### Date de création — `created_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif · Défaut : date et heure d'insertion
- Alimenté par : la base · Lien : aucun

*Exemple : `2026-05-12 08:30:00`*

### Date de dernière modification — `updated_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif (renseigné en pratique sur toutes les lignes)
- Alimenté par : la base, automatiquement à chaque insertion et modification · Lien : aucun

*Exemple : `2026-10-19 13:40:25`*

### Code département — `departement`
- Type : texte (2 ou 3 caractères) · Remplissage : calculé par la base (colonne générée, V010)
- Alimenté par : calcul à partir de `code_insee` · Lien : Code officiel géographique (INSEE)

Deux premiers caractères du code INSEE, ou trois pour l'outre-mer (codes commençant par 97 ou 98). La Corse donne donc `2A` ou `2B`. Personne n'écrit cette colonne.

Valeurs possibles : codes départementaux (`01` à `95`, `2A`, `2B`, `971` à `976`, `98x`)
*Exemple : `75`*
