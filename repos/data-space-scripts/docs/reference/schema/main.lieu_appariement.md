# `main.lieu_appariement` — Mémoire du rapprochement des lieux Coop et cartographie

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-11-04 · **Tickets** : #2224, #2225

## Rôle

Une ligne de `main.lieu_appariement` affirme ou propose que **tel record du fichier national de la cartographie décrit tel lieu du registre** ([`main.lieu_inclusion`](main.lieu_inclusion.md)) géré par la Coop. La table est la **mémoire durable** de ce rapprochement : le fichier national est rechargé intégralement chaque nuit et ses identifiants composites changent au gré des fusions de doublons faites par mednum-cli, alors qu'un rapprochement établi, ou une décision humaine, doit survivre d'un jour à l'autre.

Elle est alimentée chaque jour par le DAG `lieu-appariement-dag.py` (après l'import de la cartographie) et consultée :

- par l'application **MIN**, qui présente aux administrateurs la file des candidats à valider et y enregistre leurs décisions ;
- via la vue `dataviz.lieu_appariements_a_valider` (file de revue) ;
- par l'agent **Nao**, via `llm.lieu_appariement`.

Contexte : chantier de refonte des lieux d'inclusion (SEPT #1724), [`cycle-de-vie-lieux-personnes.md` § 2.1](../regles/cycle-de-vie-lieux-personnes.md#21-les-sources).

## Identité et clés

- Clé primaire : `id` (entier attribué automatiquement)
- Clés uniques : (`carto_segment`, `lieu_id`) (contrainte `lieu_appariement_ukey`)
- Clés étrangères : aucune déclarée. `lieu_id` désigne `main.lieu_inclusion.id` par valeur ; la cohérence est assurée par le DAG, qui purge à chaque run les lignes dont le lieu n'existe plus. Ce choix date de la période où `main.lieu_inclusion` devait devenir une vue (V152).
- Volumétrie indicative : ~11 100 lignes (base dev au 2026-10-22) : ~10 560 preuves automatiques, ~530 candidats à valider, 1 candidat validé.

## Cycle de vie

Le DAG `lieu-appariement-dag.py` procède en deux temps à chaque run :

1. **Preuve par les segments d'identifiant** (`methode = segment_coop`). Quand mednum-cli fusionne un lieu Coop avec un lieu d'une autre source, l'identifiant du record devient composite, par exemple `Coop-numérique_<identifiant Coop>__France-Services_1234`. Ce record prouve que le segment `France-Services_1234` décrit le même lieu que le lieu Coop. Chaque segment est enregistré avec le statut `auto`, sans revue humaine. Cette mémoire survit au jour où la Coop ne serait plus une source du fichier national : le record redevenu `France-Services_1234` reste rattaché au lieu.
2. **Détection par similarité** (`methode = similarite`). Pour les records purement externes (sans segment Coop), le DAG compare chaque record aux lieux Coop vivants de la même commune (même code INSEE) et calcule un score sur le nom, l'adresse et la distance. Les paires dont le score global atteint le seuil (83 par défaut, seuil repris de mednum-cli) entrent dans la **file de revue** avec le statut `a_valider`.

Règles de mise à jour :

- une paire déjà connue est rafraîchie (snapshot du record, scores, `derniere_detection`) ;
- une décision humaine (`valide`, `rejete`) n'est **jamais** écrasée par un run ; une preuve par segment peut promouvoir un candidat `a_valider` en `auto`, jamais l'inverse ;
- une paire qui n'est plus observée dans le fichier national n'est **pas supprimée** : seule `derniere_detection` cesse d'avancer ;
- les lignes dont le lieu a disparu du registre sont supprimées en fin de run.

La décision humaine est saisie dans MIN : passage du statut à `valide` ou `rejete`, avec l'auteur et la date. MIN ne peut modifier que ces trois colonnes (droits limités par la base, V156).

## Choix de conception

- **Clé = segment d'identifiant, pas identifiant complet** (V152) : l'identifiant composite d'un record change à chaque recomposition des fusions, alors que chaque segment (l'identifiant du record chez sa source d'origine) est stable. Indexer la mémoire par segment permet qu'un rejet humain survive aux changements d'identifiant, sans que le candidat ne remonte à chaque run.
- **Deux niveaux de confiance** : une fusion faite par mednum-cli vaut preuve (`auto`) ; une ressemblance calculée n'est qu'un candidat soumis à un humain (`a_valider`). La décision humaine prime toujours sur le calcul, y compris sur une preuve par segment (une fusion mednum-cli peut être erronée).
- **Snapshot du record** : le nom, l'adresse et la commune du record (`carto_nom`, `carto_adresse`, `carto_commune`) et son dernier identifiant complet sont copiés dans la table, pour afficher la file de revue sans dépendre des tables de chargement, reconstruites chaque nuit.
- **Pas de clé étrangère vers le registre** (V152) : la table devait survivre à la transformation temporaire de `main.lieu_inclusion` en vue ; la cohérence est maintenue par la purge du DAG.
- **Mémoire, pas action** : la table ne modifie pas le registre, conformément à [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md) (aucun traitement de l'entrepôt n'écrit le registre à la place d'une application). Elle documente les rapprochements ; leur exploitation (fusion effective de lignes, transfert d'identifiant) relève d'autres traitements *(étapes de fusion du chantier #1724, sens à confirmer pour l'état actuel)*.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-de-la-paire-id) | entier | oui (automatique) | Identifiant de la paire |
| [`carto_segment`](#segment-didentifiant-cartographie-carto_segment) | texte | oui | Segment d'identifiant du record cartographie |
| [`lieu_id`](#lieu-rapproché-lieu_id) | entier | oui | Lieu du registre rapproché |
| [`carto_record_id`](#dernier-identifiant-complet-observé-carto_record_id) | texte | oui | Dernier identifiant complet observé |
| [`source`](#source-du-record-source) | texte | non | Source du record cartographie |
| [`methode`](#méthode-de-rapprochement-methode) | texte | oui | Méthode de rapprochement |
| [`statut`](#statut-statut) | texte | non (défaut) | Statut de la paire |
| [`score_nom`](#score-du-nom-score_nom) | entier court | non | Score de similarité du nom |
| [`score_adresse`](#score-de-ladresse-score_adresse) | entier court | non | Score de similarité de l'adresse |
| [`score_distance`](#score-de-proximité-score_distance) | entier court | non | Score de proximité géographique |
| [`score_global`](#score-global-score_global) | entier court | non | Score global |
| [`distance_m`](#distance-en-mètres-distance_m) | entier | non | Distance en mètres |
| [`carto_nom`](#nom-du-record-carto_nom) | texte | non | Nom du record (snapshot) |
| [`carto_adresse`](#adresse-du-record-carto_adresse) | texte | non | Adresse du record (snapshot) |
| [`carto_commune`](#commune-du-record-carto_commune) | texte | non | Commune du record (snapshot) |
| [`premiere_detection`](#première-détection-premiere_detection) | horodatage | non (défaut) | Première observation de la paire |
| [`derniere_detection`](#dernière-détection-derniere_detection) | horodatage | non (défaut) | Dernière observation de la paire |
| [`decide_par`](#auteur-de-la-décision-decide_par) | texte | non | Auteur de la décision humaine |
| [`decide_le`](#date-de-la-décision-decide_le) | horodatage | non | Date de la décision humaine |

### **Identifiant de la paire\*** — `id`
- Type : entier · Remplissage : obligatoire, attribué automatiquement par la base
- Alimenté par : la base à l'insertion · Lien : aucun

*Exemple : `5120`*

### **Segment d'identifiant cartographie\*** — `carto_segment`
- Type : texte · Remplissage : obligatoire
- Alimenté par : `lieu-appariement-dag.py`, découpage de l'identifiant du record sur le séparateur `__` · Lien : identifiant mednum-cli (champ `id` du standard LaMednum)

Un segment est l'identifiant du record chez sa source d'origine, préfixé du nom de la source. Il reste stable même quand mednum-cli recompose l'identifiant complet en fusionnant des doublons. C'est, avec `lieu_id`, la clé de la mémoire. Pour une preuve par segment, le segment Coop lui-même fait partie des segments enregistrés.

*Exemple : `France-Services_1234`*

### **Lieu rapproché\*** — `lieu_id`
- Type : entier · Remplissage : obligatoire
- Alimenté par : `lieu-appariement-dag.py` · Lien : `main.lieu_inclusion.id`

Lieu du registre auquel le record est rapproché. Il s'agit toujours d'un lieu Coop (portant un `structure_coop_id`). Un même lieu peut avoir plusieurs segments (un par source fusionnée) et un même segment peut être candidat pour plusieurs lieux.

*Exemple : `48213`*

### **Dernier identifiant complet observé\*** — `carto_record_id`
- Type : texte · Remplissage : obligatoire
- Alimenté par : `lieu-appariement-dag.py` (snapshot à chaque observation) · Lien : identifiant mednum-cli

Identifiant complet, éventuellement composite, du dernier record observé portant ce segment. Il peut différer de `main.lieu_inclusion.structure_cartographie_nationale_id`.

*Exemple : `Coop-numérique_0f3c2a1e-1111-4a2b-9c3d-123456789abc__France-Services_1234`*

### Source du record — `source`
- Type : texte · Remplissage : facultatif
- Alimenté par : `lieu-appariement-dag.py`, source déclarée dans le fichier national · Lien : champ `source` du standard LaMednum

Valeurs observées les plus fréquentes : `Coop numérique` | `dora` | `France Services` | `RhinOcc` | `Res-in` | `Hinaura` | `SIILAB` | `Manche` | …
*Exemple : `France Services`*

### **Méthode de rapprochement\*** — `methode`
- Type : texte (liste fermée, contrôlée par la base) · Remplissage : obligatoire
- Alimenté par : `lieu-appariement-dag.py` · Lien : aucun

`segment_coop` : rapprochement prouvé par la fusion d'un record Coop avec ce segment dans le fichier national. `similarite` : candidat détecté par score de ressemblance. Un candidat par similarité confirmé ensuite par une fusion passe en `segment_coop`.

Valeurs possibles : `segment_coop` | `similarite`
*Exemple : `similarite`*

### Statut — `statut`
- Type : texte (liste fermée, contrôlée par la base) · Remplissage : toujours renseigné · Défaut : `a_valider`
- Alimenté par : `lieu-appariement-dag.py` (`auto`, `a_valider`), MIN (`valide`, `rejete`) · Lien : aucun

`auto` : preuve par segment, pas de revue requise. `a_valider` : candidat en attente de revue humaine. `valide` : confirmé par un humain. `rejete` : infirmé par un humain ; ce statut empêche le candidat de remonter dans la file aux runs suivants.

Valeurs possibles : `auto` | `a_valider` | `valide` | `rejete`
*Exemple : `a_valider`*

### Score du nom — `score_nom`
- Type : entier court (0 à 100) · Remplissage : facultatif (renseigné pour les candidats par similarité)
- Alimenté par : `lieu-appariement-dag.py` · Lien : aucun

Similarité entre le nom du record et celui du lieu, après mise en minuscules et suppression des accents (similarité par trigrammes).

*Exemple : `91`*

### Score de l'adresse — `score_adresse`
- Type : entier court (0 à 100) · Remplissage : facultatif (absent si l'une des deux adresses manque)
- Alimenté par : `lieu-appariement-dag.py` · Lien : aucun

Similarité entre l'adresse du record et le numéro et la voie de l'adresse du lieu, calculée comme pour le nom.

*Exemple : `78`*

### Score de proximité — `score_distance`
- Type : entier court (0 à 100) · Remplissage : facultatif (absent si une position manque)
- Alimenté par : `lieu-appariement-dag.py` · Lien : aucun

Vaut 100 à distance nulle et décroît linéairement jusqu'à 0 à 1 kilomètre.

*Exemple : `95`*

### Score global — `score_global`
- Type : entier court (0 à 100) · Remplissage : facultatif
- Alimenté par : `lieu-appariement-dag.py` · Lien : méthode reprise de la détection de doublons de mednum-cli

Moyenne des composantes disponibles (nom toujours, adresse et distance si elles existent). Seules les paires dont le score atteint le seuil du run (83 par défaut, paramétrable) sont enregistrées. Une paire passée en `segment_coop` peut conserver les scores calculés lorsqu'elle était candidate.

*Exemple : `88`*

### Distance en mètres — `distance_m`
- Type : entier · Remplissage : facultatif
- Alimenté par : `lieu-appariement-dag.py`, calcul géodésique entre la position du record et celle de l'adresse du lieu · Lien : aucun

*Exemple : `48`*

### Nom du record — `carto_nom`
- Type : texte · Remplissage : facultatif
- Alimenté par : `lieu-appariement-dag.py` (snapshot) · Lien : champ `nom` du standard LaMednum

*Exemple : Espace France Services de Ville-Exemple*

### Adresse du record — `carto_adresse`
- Type : texte · Remplissage : facultatif
- Alimenté par : `lieu-appariement-dag.py` (snapshot) · Lien : champ `adresse` du standard LaMednum

*Exemple : 12 rue de la Mairie*

### Commune du record — `carto_commune`
- Type : texte · Remplissage : facultatif
- Alimenté par : `lieu-appariement-dag.py` (snapshot) · Lien : champ `commune` du standard LaMednum

*Exemple : Ville-Exemple*

### Première détection — `premiere_detection`
- Type : horodatage (sans fuseau) · Remplissage : toujours renseigné · Défaut : date et heure d'insertion
- Alimenté par : la base à la première insertion · Lien : aucun

*Exemple : `2026-08-19 15:22:51`*

### Dernière détection — `derniere_detection`
- Type : horodatage (sans fuseau) · Remplissage : toujours renseigné · Défaut : date et heure d'insertion
- Alimenté par : `lieu-appariement-dag.py` à chaque run où la paire est observée · Lien : aucun

Date du dernier run où la paire était observable dans le fichier national. Une paire absente n'est pas supprimée : une date ancienne signale un record disparu du fichier ou dont l'identifiant a changé.

*Exemple : `2026-10-19 10:00:03`*

### Auteur de la décision — `decide_par`
- Type : texte · Remplissage : facultatif (renseigné avec `valide` ou `rejete`)
- Alimenté par : MIN, script de traitement en masse des doublons · Lien : aucun

Identifiant de la personne qui a tranché dans MIN (en pratique son adresse de messagerie professionnelle). **Donnée à caractère personnel, non exposée publiquement.** Une paire écrite par le traitement en masse des doublons (`scripts/apparier_doublons_lieux.py`, SEPT #2224, #2225) porte à la place la signature de son lot, par exemple `doublons-lot-A (SEPT #2224)` ou `doublons-lot-E (SEPT #2225)`. Une telle paire peut relier deux fiches externes : sans lieu Coop dans le groupe, `lieu_id` désigne la fiche externe qui survit.

*Exemple : `prenom.nom@exemple.fr`*

### Date de la décision — `decide_le`
- Type : horodatage (sans fuseau) · Remplissage : facultatif (renseigné avec `valide` ou `rejete`)
- Alimenté par : MIN, script de traitement en masse des doublons · Lien : aucun

*Exemple : `2026-09-02 14:05:00`*
