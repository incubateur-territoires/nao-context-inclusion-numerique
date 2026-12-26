# ADR-002 : Le registre des lieux fait foi, aucun traitement n'écrit à la place d'une application

**Date** : 2026-10-15
**Statut** : Accepté
**Décideurs** : équipe dataspace, équipe Coop numérique, équipe MIN
**Périmètre** : transverse (dataspace, coop, min)
**Tickets / MR** : #2102, !1029 (`V184`, `V185`), #2101

## Contexte

Un lieu d'inclusion vit dans le registre partagé `main.lieu_inclusion`. Jusqu'au 15/10/2026, le filet quotidien du dataspace (`etl/load/registre_lieux_coop.py`, DAG `coop-import`) réalignait chaque nuit toute ligne coop du registre sur `coop.lieu_inclusion`, sur une vingtaine de champs, dont `deleted_at` et la visibilité cartographique. Il inscrivait aussi les lieux coop absents du registre et posait `deleted_at` sur les orphelins.

Conséquence : toute correction faite dans MIN sur un lieu géré dans la Coop (environ 12 800 lieux vivants) était effacée le lendemain. D'où la lecture seule de ces lieux dans MIN (#1951).

Or la Coop écrit chaque modification de lieu dans sa table et dans le registre, dans une même transaction, et affiche la fiche lue dans le registre. L'équipe Coop l'a confirmé le 15/10/2026 ; la note de coordination est versionnée dans [`chantiers/1724-lieux-inclusion/contrat-coop-lieux-v2-20260909.md`](../chantiers/1724-lieux-inclusion/contrat-coop-lieux-v2-20260909.md).

## Décision

1. **Le registre `main.lieu_inclusion` fait foi**, pour tous les lieux, ceux gérés dans la Coop compris. Une mise à jour faite au registre a raison.
2. **Aucun traitement du dataspace n'écrit le registre à la place d'une application** : ni réalignement sur `coop.lieu_inclusion`, ni inscription d'office, ni retrait des orphelins. Chaque application écrit ses propres modifications et les signe (`updated_at_<application>`, `source`, `edited_by`).
3. Le dataspace **constate sans corriger** : le DAG `verification-coherence-lieux-coop` signale chaque jour, en lecture seule, un lieu coop vivant absent du registre ou une inscription orpheline (verdict OK/NOK sur Mattermost).

Côté MIN, la part applicative (signature des écritures, validation par la bibliothèque du standard, actions ouvertes) est actée par [MIN-ADR-006](https://github.com/anct-cnum/suite-gestionnaire-numerique/blob/main/docs/adr/006-lieux-coop-modifies-au-registre.md).

## Alternatives envisagées

- **Garder le filet, MIN en lecture seule sur les lieux Coop** : bloque les corrections des gestionnaires, alors que la Coop lit déjà le registre.
- **Garder le filet en excluant les champs modifiables par MIN** : le filet et MIN se disputeraient les mêmes colonnes, et la liste serait à tenir à jour à chaque écran.
- **Le filet corrige, mais seulement les anomalies** (lieu absent, orphelin) : il continuerait d'écrire à la place de la Coop, sur des cas que la Coop sait traiter et qui doivent rester rares.

## Conséquences

- Le DAG `coop-import` et `etl/load/registre_lieux_coop.py` sont supprimés (!1029) ; le compteur `mediateurs_en_activite` est calculé à la lecture (`V185`).
- `main.lieu_divergences_coop` montre désormais des écarts légitimes (corrections MIN), plus des anomalies (`V184`).
- Une écriture Coop qui oublierait le registre (script, backfill) n'est plus rattrapée : elle n'est signalée que si elle crée un lieu sans inscription au registre.
- Une suppression MIN d'un lieu Coop peut être annulée si un médiateur réenregistre le lieu. La Coop juge ce retour légitime.
- Les règles en vigueur sont dans [`reference/regles/cycle-de-vie-lieux-personnes.md`](../reference/regles/cycle-de-vie-lieux-personnes.md).
- Application de [ADR-001](001-entrepot-plateforme-applications-au-dessus.md) : le registre est une donnée de l'entrepôt, les applications l'écrivent selon ses règles.
- **Signal de réexamen** : la Coop cesse de double-écrire ou de lire le registre, ou les écritures Coop hors registre deviennent fréquentes dans la vérification quotidienne.
