# Documentation du schéma de données — points à arbitrer

> **Statut** : brouillon · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

Relevés faits le 2026-10-22 pendant la rédaction de `docs/reference/schema/` (base dev à V185). Chaque point est soit une question de sens à trancher par le métier, soit un écart constaté entre la base, les migrations et la documentation existante. Les fiches concernées portent la mention *(sens à confirmer)* là où le doute subsiste.

## 1. Écarts entre base, code et documentation existante

### Exposition API (`api.*`)
- Le rôle `postgrest_anct_incub` n'a plus de droit de lecture sur `api.carto` depuis la recréation de la vue en V162 ; `docs/reference/api/postgrest.md` le mentionne encore.
- `api.feuille_de_route` renvoie une erreur de permission en dev : le propriétaire de la vue ne peut pas lire la table MIN sous-jacente. À vérifier en prod.
- `api.carto_region` et `api.carto_departement` n'appliquent pas les deux filtres de publication de `api.carto` (lieu référencé dans la cartographie, lieu non supprimé) : 19 569 lieux comptés contre 18 846 exposés.
- Les commentaires de colonnes posés en V030 et V055 ont été perdus à la recréation des vues `api.carto`, `carto_region`, `carto_departement` : la documentation OpenAPI générée par PostgREST est vide pour ces colonnes.
- `postgrest.md` est en retard sur la base : filtre des lieux supprimés absent, `aidant_connect_id` documenté en texte alors qu'il est entier, `pivot` présenté comme un SIRET alors qu'il vaut toujours `00000000000000`.
- `structure_employeuse.id` dans `api.carto` désigne tantôt une structure administrative, tantôt un lieu, sans indicateur pour les distinguer.

### Lieux et adresses
- La tâche de réconciliation des identités Coop de `lieu-appariement-dag.py` inscrit encore au registre les lieux Coop absents, alors que la règle #2102 prévoit un simple signalement.
- `docs/reference/sources/cartographie-nationale.md` (branche 0b) décrit le sens de fusion inverse de celui du code : c'est la ligne Coop qui reçoit l'identifiant cartographie.
- Commentaires SQL de `main.lieu_inclusion` périmés : le commentaire de table parle encore d'une vue ; ceux de `structure_cartographie_nationale_id` et `siret_a_l_enrichissement` citent une table d'association supprimée en V123 ; celui de `updated_at_coop` cite un DAG disparu.
- `lieu_inclusion.mediateurs_en_activite` est déclarée obsolète mais ~12 900 lignes portent encore des valeurs figées.
- `main.adresse.repetition` n'est pas homogène (NULL ou chaîne vide, `bis` ou `b`, casse variable) ; la cartographie et la Coop écrivent toujours une chaîne vide, l'indice de répétition est perdu.
- Aucune colonne de `main.adresse` ne conserve le score de géocodage (présent seulement dans `staging.geocodage__cache`).

### Structures et contacts
- `regles-survivance.md` dit que `sirene-backfill-dag.py` met à jour `main.structure` (table supprimée) : le code met à jour `structure_administrative`.
- `cycle-de-vie-structures-membres.md` §1.3 : « siège = `denomination_antenne` nulle » est faux pour un établissement secondaire ayant son propre SIRET.
- Le commentaire en base de `denomination_antenne` (« NULL = entité unique ») diffère de la sémantique retenue (« NULL = image INSEE fidèle »).
- `flux-globaux.md` cite encore `main.contact_structure` et `main.structure`.
- `main.contact` est nominative (nom, prénom, email de personne), sans trigger `updated_at` ni contrainte d'unicité. `edited_by` contient des noms de rôles de base de données hérités de l'ancienne table.
- `updated_at_idposte`, `rna` et `ridet` sont vides en base dev ; `etat_administratif` contient aussi des codes `A`/`F` venant de l'ancien import Coop.

### Personnes
- Soft delete par Aidants Connect : `sources/aidants-connect.md` dit que l'import ne touche pas `deleted_at`/`deleted_by`, V171 et `cycle-de-vie` §1.5 disent le contraire, `regles-survivance.md` dit « coop exclusivement » ; 6 190 lignes portent `deleted_by = {aidants-connect}`.
- 32 lignes ont `deleted_by` renseigné mais `deleted_at` vide.
- `api.carto` et `cycle-de-vie` §3.7 se replient sur `contact->'idposte'->'telephone'`, sous-clé jamais observée en base.
- `cycle-de-vie` §3.7 cite encore le repli sur `mail_perso`, retiré par V170.
- Une ligne de `main.personne` conserve l'ancien format du JSONB `contact` (clés antérieures à V046).
- V126 et le commentaire de `main.ac_accompagnements_mensuels` parlent d'un snapshot mensuel ; le chargement est quotidien.
- 69 aidants de `ac_accompagnements_mensuels` n'ont pas de fiche personne ; pas de FK et types différents (`bigint` contre `integer`).
- `regles-survivance.md` attribue les fusions de doublons au seul DAG Aidants Connect alors que `personne-reconciliation-dag.py` existe.
- `activites_coop` contient 3 dates aberrantes (an 0006 à 2525).

### Dispositif Conseiller numérique
- Le commentaire de `main.poste` dit « `personne_id` NULL si vacant » ; 334 des 572 lignes vacantes portent une personne.
- `poste`, `contrat`, `formation` et `subvention` sont vidées et rechargées à chaque run avec renumérotation : les `id` ne sont pas stables.
- `subvention.poste_id` pointe vers une ligne arbitraire parmi celles d'un même idPoste (jusqu'à 6 lignes).
- Les dates de convention DGE sont identiques à celles de la DITP sur 100 % des lignes.
- Le commentaire de `formation.parcours` liste 3 valeurs, 7 sont autorisées et observées.
- `origine_transfert` n'est jamais renseignée, y compris pour les 134 postes en `transfert`.
- Valeurs douteuses : `montant_subvention_v1` jusqu'à 3 780 900 € et une valeur négative ; 4 contrats avec rupture antérieure au début ; `etat_instruction_v1 = 0` sur 3 lignes.

### Transverse
- ADR : [DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md) (entrepôt = plateforme, MIN et Coop = applications au-dessus ; statut « Proposé ») et [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md) (le registre des lieux fait foi) arrivent par !1033 et sont cités par le README et les fiches concernées. Les autres choix de conception citent encore la migration ou le document de règles correspondant ; leur extraction en ADR reste à faire (chantier #2058).
- Le commentaire de `main.structure_administrative` renvoie à `docs/refonte-structure-plan.md`, à vérifier.
- `CONTRIBUTING.md` est daté (Airflow 2.x, black/flake8).

## 2. Questions de sens pour le métier

| Objet | Question |
|---|---|
| `api.carto.date_maj` | Origine de la valeur `1970-01-01` sur 587 lieux |
| `api.carto_region`, `api.carto_departement` | Usage réel par le site de la cartographie |
| `api.aidants_connect` | Sens exact de `nb_accompagnements` ; absence de filtre d'activité volontaire ou non |
| `lieu_appariement` | Qui exploite la table aujourd'hui pour fusionner les lignes |
| `lieu_divergences_coop` | Pourquoi adresse, `nom_usage`, visibilité et `deleted_at` ne sont pas comparés |
| `structure_administrative` | Usage de `ridet` pour la Polynésie ; périmètre de `nb_mandats_ac` ; `last_sirene_enrich_at = 1900-01-01` (8 lignes) ; clé `courriels.email_0` ; nature de `telephone` dans le JSONB ; rôle de `est_referent_fne` côté MIN |
| `personne` | `formation_fne_ac` (lien FNE déduit du nom) ; période couverte par `nb_accompagnements_ac` ; écrivain réel derrière `edited_by = 'sonum'` ; écrivains actuels de `deleted_at` |
| `activites_coop` | Sens de `lieu_code_insee` pour les activités à distance ou à domicile |
| `poste` | `typologie = dns` ; sens de `origine_transfert` ; personne présente sur des lignes `vacant` ou `rendu` |
| `formation` | Les 4 parcours non décrits (105h, 280h, 350h, 420h) ; `lot`, `pix`, `remn` |
| `subvention` | HT ou TTC des montants ; motif des avoirs (montants négatifs) ; `mois_utilises_dgcl` jusqu'à 143 ; 3e tranche datée jusqu'en 2028 |

## 3. Suites proposées

1. Trancher les questions de la section 2 et reporter les réponses dans les fiches (supprimer les mentions *(sens à confirmer)*).
2. Corriger les commentaires SQL périmés dans une migration dédiée, en reprenant les définitions des fiches (`COMMENT ON`), pour que PostgREST et Metabase exposent la même documentation.
3. Mettre à jour les documents de règles et de sources cités en section 1.
4. Ouvrir des tickets de qualité de données pour les valeurs aberrantes (subventions, contrats, dates d'activités, `deleted_by` sans `deleted_at`).
5. Rétablir le droit du rôle `postgrest_anct_incub` sur `api.carto` si ce rôle est toujours utilisé, et aligner les filtres de `carto_region` / `carto_departement` sur `api.carto`.
