# CI/CD Orchestrator - Validation des imports ETL

## Vue d'ensemble

Le fichier `ci-cd-dag.py` génère dynamiquement **4 DAGs CI/CD** via une factory :

- **3 DAGs schedulés** (`ci-cd-carto-dag-import`, `ci-cd-aidants-connect-import`, `ci-cd-schema-idPoste`) qui remplacent les schedules des DAGs feuilles. Chaque exécution passe par la validation CI/CD (restore, snapshots, évaluation, verdict) avant de déployer en prod.
- **1 DAG manuel** (`ci-cd-orchestrator`) qui permet de sélectionner le DAG cible via un paramètre enum (`carto-dag-import` par défaut, `schema-idPoste`, `aidants-connect-import`).

Les DAGs feuilles (`carto-dag-import`, `aidants-connect-import`, `schema-idPoste`) n'ont plus de schedule propre (`schedule=None`) et sont uniquement déclenchés par les DAGs CI/CD.

> **#2102 (15/10/2026)** : `ci-cd-coop-import` est retiré avec le DAG `coop-import`, remplacé par
> `verification-coherence-lieux-coop` — une vérification en lecture seule, planifiée directement
> (`0 8 * * *`), qui n'a rien à restaurer, comparer ni déployer. Voir
> [`coop.md`](../reference/sources/coop.md), y compris l'action manuelle post-déploiement
> (supprimer l'ancien `coop-dag.py` resté sur le serveur Airflow).

## DAGs générés

| DAG ID | Schedule | Cible | `auto_deploy_prod` par défaut |
|--------|----------|-------|-------------------------------|
| `ci-cd-carto-dag-import` | `0 1 * * *` | `carto-dag-import` | `true` |
| `ci-cd-aidants-connect-import` | `0 5 * * *` | `aidants-connect-import` | `true` |
| `ci-cd-schema-idPoste` | `timedelta(weeks=2)` | `schema-idPoste` | `true` |
| `ci-cd-orchestrator` | None (manuel) | sélectionnable | `false` |

## Architecture (par DAG)

```
restore_backup
    -> snapshot_avant (comptage + personnes + validation)
        -> trigger_dag_cible (DAG d'import sur dataspace_test)
            -> snapshot_apres
                -> evaluer (3 rapports comparés)
                    -> decide_deploy_prod (ShortCircuitOperator)
                        -> trigger_dag_prod (DAG cible sur sonum-prod-db)
                    -> notifier_mattermost (trigger_rule=all_done, attend evaluer + trigger_dag_prod)
```

`decide_deploy_prod` laisse passer uniquement si `auto_deploy_prod=True` ET verdict `OK`.
Sinon, `trigger_dag_prod` est skippé et `notifier_mattermost` se déclenche quand même (`all_done`).

## Paramètres du DAG

| Param | Type | Défaut | Description |
|-------|------|--------|-------------|
| `dag_cible` | string (ou enum pour le DAG manuel) | dépend du DAG | DAG à tester |
| `seuil_tolerance` | number | `3.0` | % max de diminution autorisée par métrique entre les rapports avant/après le run de test. **N'est pas transmis au DAG cible** (voir [Deux seuils](#deux-seuils-rapport-cicd-et-garde-du-dag-cible)) |
| `conf_cible` | object | `{}` | Surcharge des params du DAG cible, transmise au run de test **et** au run prod. Ex. `{"garde_baisse_max_pct": 7}` pour `schema-idPoste` |
| `db_conn_id` | enum | `sonum-test-db` | Connexion Airflow vers la base de test |
| `auto_deploy_prod` | boolean | `true` (schedulés) / `false` (manuel) | Si activé, déclenche automatiquement le DAG cible sur `sonum-prod-db` après un verdict OK |

### `conf_cible` : régler le DAG cible depuis l'orchestrateur

Les deux déclenchements (`trigger_dag_cible`, `trigger_dag_prod`) transmettent
`conf_cible` fusionné avec la base imposée : `{**conf_cible, "db_conn_id": <base>}`.
`db_conn_id` est **toujours** celui de l'orchestrateur (`sonum-test-db` puis
`sonum-prod-db`) : une clé `db_conn_id` dans `conf_cible` est écrasée.

Une clé de la conf remplace le `Param` du même nom dans le DAG cible
(comportement Airflow par défaut). Une clé que le DAG cible ne déclare pas est
**ignorée sans erreur** : vérifier l'orthographe du nom de `Param` dans le
fichier du DAG cible. La conf effectivement transmise est loguée par la tâche
de déclenchement et rappelée dans le message Mattermost (ligne « Conf cible »).

La fusion est faite dans l'opérateur (`_TriggerDagCible`, `ci-cd-dag.py`) et
non par template : `conf` est rendu par Jinja clé par clé, un dict entier ne
peut pas y être injecté sans `render_template_as_native_obj`, qui changerait le
rendu de tous les templates du DAG (variables d'environnement du restore).

## Deux seuils : rapport CI/CD et garde du DAG cible

Un run `ci-cd-schema-idPoste` passe par **deux contrôles de volume
indépendants**, qui ne se règlent pas au même endroit :

| | `seuil_tolerance` (orchestrateur) | `garde_baisse_max_pct` (`schema-idPoste`) |
|---|---|---|
| Défaut | 3 % | 5 % |
| Où | tâche `evaluer` de `ci-cd-dag.py` | tâche `garde_volume` de `schema-idPoste.py` |
| Quand | **après** le run de test, sur la base de test | **pendant** chaque run idposte (test et prod), **avant** tout `TRUNCATE` |
| Compare | les 3 rapports (comptage, personnes, validation) avant / après le run | `main.contrat` de la base cible / le silver du fichier téléchargé (`staging.idposte__contrat` du run) : contrats, contrats non rompus |
| Si dépassé | verdict NOK : le run de test a déjà écrit dans la base de test, le **déploiement prod est sauté** | le run échoue **sans rien écrire** dans `main` (`AirflowFailException`, pas de retry) |
| Réglage | param `seuil_tolerance` de l'orchestrateur | param du DAG `schema-idPoste` ; depuis l'orchestrateur : `conf_cible = {"garde_baisse_max_pct": …}` |

**Pourquoi deux seuils.** Ils ne protègent pas contre la même chose :

- **Le rapport CI/CD** juge le *résultat* d'un import, sur toutes les tables et
  pour tous les DAGs cibles (carto, aidants connect, idposte). Il ne peut agir
  qu'après coup, puisqu'il compare la base avant et après le run : son rôle est
  de décider si l'on rejoue l'import en prod. Il est générique, donc ignorant
  des règles propres à chaque source.
- **La garde idposte** juge l'*entrée* d'un import précis, avant toute écriture.
  Elle existe parce qu'idposte recharge `main.contrat` en entier
  (`TRUNCATE` + `INSERT`) et recalcule depuis lui **toutes** les affectations
  idposte (depuis le 20/10/2026) : un export partiel viderait des contrats et
  désactiverait les affectations des personnes absentes du fichier. Ce dommage
  se produirait aussi **sur la prod**, que le rapport CI/CD ne protège pas :
  le run prod re-télécharge le fichier, qui peut différer de celui validé sur
  la base de test. D'où une garde dans le DAG lui-même, comparée à la base
  cible du run, qu'il tourne sur la base de test ou sur la prod.

Leurs valeurs par défaut diffèrent pour la même raison. Les contrats non rompus
baissent normalement au rythme des ruptures (~2 %/mois mesuré en 2026) : la
garde laisse passer cette érosion entre deux imports, mais pas une chute
brutale. Le rapport CI/CD, lui, mesure un écart sur un seul run, après
application.

**Quand la garde bloque** (ex. `contrats_non_rompus : 2482 en base → 2326 dans
le fichier (-6.3 %, seuil 5.0 %)`) : seule la mesure citée dépasse le seuil.
Si le total des contrats tient, le fichier n'est pas tronqué ; la baisse vient
de ruptures nouvelles. Vérifier les dates de rupture du silver du run bloqué
(`staging.idposte__contrat WHERE run_id = …`, écrit avant la garde). Si elles
sont plausibles, relancer avec un seuil élargi : `conf_cible =
{"garde_baisse_max_pct": 7}` depuis `ci-cd-orchestrator` (ou
`ci-cd-schema-idPoste`), ou directement `schema-idPoste` avec ce param.
Augmenter `seuil_tolerance` n'a **aucun effet** sur la garde.

## Restore backup (`scripts/scw_restore_backup.sh`)

Le script fonctionne en **deux modes**, détectés automatiquement :

### Mode LOCAL (Docker Compose dev)

Détecté par la présence de `/opt/airflow/data/backups/`.

- Prend le fichier `.custom` le plus récent dans le répertoire
- `DROP DATABASE` + `CREATE DATABASE` + `pg_restore` dans le container `postgres-dataspace`
- Pas de dépendance externe

Pour tester en local, placer un dump `.custom` dans `data-airflow/backups/`.

### Mode REMOTE (Scaleway RDB prod)

Détecté par l'absence du répertoire backups local.

1. Recherche le backup Scaleway le plus récent (statut `ready`)
2. Supprime `dataspace_test` existante
3. Restaure le backup via `scw rdb backup restore`
4. Polling toutes les 30s jusqu'à complétion (timeout 30 min)
5. Attribue les permissions (`all`) aux utilisateurs listés dans la variable d'environnement `GRANT_USERS`

Garde-fou : refuse de restaurer sur `dataspace_prod`, `dataspace_dev` ou `postgres`.

#### Variables d'environnement (mode remote)

| Variable | Description |
|----------|-------------|
| `SCW_ACCESS_KEY` | Clé d'accès Scaleway |
| `SCW_SECRET_KEY` | Clé secrète Scaleway |
| `SCW_DEFAULT_PROJECT_ID` | ID du projet Scaleway (console -> Project Settings) |
| `SCW_RDB_INSTANCE_ID` | UUID de l'instance RDB |
| `SCW_RESTORE_DB_NAME` | Base cible (défaut: `dataspace_test`) |
| `SCW_POLL_INTERVAL` | Intervalle polling en secondes (défaut: `30`) |
| `SCW_POLL_TIMEOUT` | Timeout total en secondes (défaut: `1800`) |
| `GRANT_USERS` | Liste d'utilisateurs DB séparés par des espaces (permissions `all` après restore) |

#### Test manuel (sans Airflow)

```bash
export SCW_ACCESS_KEY=...
export SCW_SECRET_KEY=...
export SCW_DEFAULT_PROJECT_ID=...
export SCW_RDB_INSTANCE_ID=...
export SCW_RESTORE_DB_NAME=dataspace_test
bash scripts/scw_restore_backup.sh
```

## Rapports d'évaluation

Trois rapports sont collectés avant et après l'exécution du DAG cible :

### 1. Comptage (`scripts/rapport_comptage.py`)

Compare le nombre de lignes dans les tables principales (`main.personne`, `main.structure`, etc.).

### 2. Personnes (`scripts/rapport_personnes.py`)

Statistiques détaillées sur la vue `min.personne_enrichie` (types, statuts, labellisations, emploi).

**Catégories informatives** (non bloquantes) : `API get_mediateur (CN)` — un écart sur ces métriques affiche `INFO` mais ne produit pas de verdict NOK.

### 3. Validation (`scripts/rapport_validation.py`)

Validation de données de référence (structure Allier, statistiques financières, états postes, contrats).

## Règles de verdict

| Situation | Verdict |
|-----------|---------|
| Augmentation (ecart >= 0) | OK |
| Perte totale (avant > 0, apres == 0) | NOK |
| Diminution dans le seuil (abs(%) <= seuil) | OK |
| Diminution hors seuil | NOK |
| Catégorie informative avec écart | INFO (non bloquant) |

**Verdict global** = NOK si au moins une métrique bloquante est NOK dans l'un des 3 rapports.

## Configuration Airflow requise

### Variables Airflow

| Variable | Valeur | Usage |
|----------|--------|-------|
| `SCW_RDB_INSTANCE_ID` | UUID Scaleway | Restore backup |
| `SCW_ACCESS_KEY` | Clé Scaleway | Restore backup |
| `SCW_SECRET_KEY` | Secret Scaleway | Restore backup |
| `SCW_DEFAULT_PROJECT_ID` | Projet Scaleway | Restore backup |
| `SCW_DEFAULT_ORGANIZATION_ID` | Organisation Scaleway | Restore backup |
| `MATTERMOST_WEBHOOK_URI` | URL webhook | Notifications |
| `MATTERMOST_NOTIFICATION_CHANNEL` | Channel | Notifications |

### Connexion Airflow

`sonum-test-db` doit pointer vers `dataspace_test`.

## Gestion d'erreurs

| Point de défaillance | Comportement |
|---------------------|--------------|
| Restore échoue | DAG échoue -> callback Mattermost |
| Snapshot échoue | DAG échoue -> callback Mattermost |
| DAG cible échoue | Tâches suivantes skippées, sauf `notifier_mattermost` (all_done), qui signale le run de test en échec avec un lien vers ce run |
| Verdict NOK | DAG **réussit**, message Mattermost affiche NOK, deploy prod skippé |
| Verdict OK + `auto_deploy_prod=false` | Deploy prod skippé, notification envoyée |
| Verdict OK + `auto_deploy_prod=true` | DAG cible lancé sur `sonum-prod-db`, notification après complétion : succès ou **échec** du run prod, selon l'état réel de `trigger_dag_prod` (et non plus le seul verdict) |

### Où lire la raison d'un échec

Le message de l'orchestrateur dit **quel** run a échoué, pas **pourquoi** : la
raison est dans le DAG cible. `schema-idPoste` poste un message par tâche en
échec (`on_failure_callback` de tâche) avec l'exception, par exemple la sortie
de la garde de volume. Le message DAG (« DAG FAILURE ») ne porte pas la raison :
Airflow ne fournit pas l'exception au callback de niveau DAG.

## Usage CLI standalone

Les rapports peuvent aussi être utilisés en ligne de commande :

```bash
# Snapshot
DATABASE_URL=... python scripts/rapport_comptage.py --snapshot -o avant.json

# Évaluation avec seuil
DATABASE_URL=... python scripts/rapport_comptage.py --evaluer avant.json --seuil 3.0
```
