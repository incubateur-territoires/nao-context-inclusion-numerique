# Cycle de vie des structures administratives et des membres de gouvernance

*Ce qui fait qu'une structure change, disparaît, ou en absorbe une autre.*

> **À qui s'adresse ce document.** À quiconque doit comprendre ce qui est arrivé
> à une structure (`main.structure_administrative` — la personne morale
> identifiée par un SIRET) ou à un membre de gouvernance (`min.membre`).
> La § 1 suffit pour ne pas se tromper ; la § 4 est la liste de vérifications
> du support.
>
> **Périmètre.** Ce document ne couvre ni les lieux d'inclusion, ni les
> personnes : ils ont leurs propres règles, et elles diffèrent —
> [`cycle-de-vie-lieux-personnes.md`](cycle-de-vie-lieux-personnes.md).
> Les décisions métier sur la politique de déduplication vivent dans la note PO
> [`fusion-structures-synthese-po.md`](../../chantiers/2013-refonte-structure/fusion-structures-synthese-po.md) ;
> ici, on décrit ce que la base fait réellement.
>
> Rédigé le 23/09/2026 à partir de l'analyse qui a motivé SEPT #1973, versé au
> dépôt le 12/10/2026. Chiffres re-mesurés à cette date sur une copie restaurée.

---

## 1. Les quatre règles qui évitent les contresens

### 1.1. Une fusion ne supprime pas la structure perdante

C'est la différence majeure avec les lieux et les personnes, dont la fusion
supprime physiquement la fiche perdante. Pour une structure administrative, la
fusion est **réversible par construction** (cf. note PO § 2.e) :

- la perdante reçoit un `deleted_at` et **reste en base** ;
- ses identifiants (`siret`, `rna`, `ridet`) et ses rattachements
  (`structure_tp_id`, `structure_ac_id`, `structure_coop_id`…) passent à la
  gagnante ;
- l'opération est journalisée dans `audit.structure_merge_log`, avec les
  instantanés `winner_before` / `loser_before` / `winner_after`.

**Conséquence** : `audit.structure_merge_log` est la **seule** trace du lien
entre les deux structures. Aucune colonne des tables métier ne dit vers qui une
structure a été fusionnée. Une requête qui ne regarde que
`main.structure_administrative` conclura « structure supprimée », ce qui est
faux : elle a été absorbée, et son SIRET vit maintenant sur une autre ligne.

Le journal distingue les deux origines :

| `dag_id` | `similarity_score` | Origine | Volume (copie du 22/09/2026) |
|---|---|---|---|
| `structures-similarities-merge` | renseigné (seuil 0,7) | **appariement automatique** — DAGs dépréciés, cf. note PO § 2.d | 5 851 |
| `min-ui` | NULL | fusion **manuelle** depuis l'UI admin MIN | 37 |
| `min-ui-canonisation` | NULL | canonisation depuis l'UI admin MIN | 7 |
| `min-ui-transfert` | NULL | transfert partiel depuis l'UI admin MIN | 3 |

L'écrasante majorité des lignes vient donc des DAGs dépréciés : une fusion
récente est presque toujours un geste humain, et son auteur est identifiable
via `source.min__evenements` (§ 2).

L'équivalent pour les personnes est `audit.personne_merge_log` — mais là, la
perdante est bien supprimée.

### 1.2. Les identifiants de structures et de lieux se recouvrent

Les id de `main.structure_administrative` et de `main.lieu_inclusion` sont des
entiers tirés de séquences distinctes : **un même nombre désigne une structure
et un lieu, sans aucun rapport entre eux**. Un identifiant nu, dans un
signalement, un export ou un ticket, est donc ambigu — toujours préciser de
quelle table il vient, et vérifier les deux avant de répondre.

### 1.3. Un SIRET porte souvent plusieurs lignes

- le **siège** : `denomination_antenne IS NULL` ;
- ses **antennes** : `denomination_antenne` renseignée ;
- et parfois une ligne **recréée** par un import postérieur à une fusion, sous
  un autre `structure_coop_id`.

Compter « une structure = un SIRET » produit des conclusions fausses. Lister
toutes les lignes du SIRET avec leur `deleted_at` et leur `created_at` avant de
conclure quoi que ce soit.

### 1.4. La suppression d'un membre de gouvernance est un statut, pas une date

`min.membre.statut` vaut `candidat`, `confirme` ou `supprimer`, avec
`date_suppression` en complément. La ligne reste, le statut bascule : un membre
« supprimé » n'a ni `deleted_at`, ni disparition de la table. Son `id` est par
ailleurs un identifiant **métier**, en texte, dont la forme encode la nature du
membre : `epci-<siren>-<dept>`, `departement-<dept>-<gouvernance>`,
`structure-<siret>-<dept>`, `commune-<insee>-<gouvernance>`. Ce n'est jamais un
entier.

⚠️ Fusionner une structure ne touche pas à son membre de gouvernance. Les deux
opérations sont indépendantes, et peuvent être faites par des personnes
différentes à des moments différents.

---

## 2. Qui a fait quoi, et quand

Les modifications passées par l'application MIN sont journalisées dans
`source.min__evenements`, une table append-only du schéma bronze :

| Champ (dans `donnee`) | Contenu |
|---|---|
| `action` | `insert`, `update`, `delete` |
| `entity_id` | **texte** — id numérique de structure **ou** id métier de membre, selon `source_key` |
| `user_id` | se joint à `min.utilisateur.id` |
| `value.old` / `value.new` | uniquement les colonnes réellement modifiées |

`source_key` nomme la table touchée (`main.structure_administrative`,
`min.membre`, `min.utilisateur`, `main.contact`…).

C'est la seule source pour l'auteur et l'horodatage d'un changement. Les flux
ETL, eux, ne passent pas par là : ils se tracent par `edited_by` et les
`updated_at_<source>` sur les lignes elles-mêmes.

---

## 3. Ce qui est exposé à l'outil LLM

Le rôle `nao_ro` (lecture seule) ne voit que le schéma `llm` : vues curées, sans
aucune donnée nominative (V102/V103, puis V172 pour l'historique). Les journaux
d'audit et `source.min__evenements` y sont exposés via `llm.structure_merge_log`,
`llm.personne_merge_log` et `llm.evenement`, dont les instantanés JSONB sont
purgés clé à clé.

Les règles ci-dessus sont redites en `COMMENT ON` sur le schéma et sur chaque
vue (V172, V173), pour que l'outil ne les redécouvre pas à chaque question. La
preuve d'absence de PII est tracée en **T-09** de la matrice de preuve du trio
lieux/personnes, adossée à `tests/test_llm_sans_pii.py`.

---

## 4. Pour le support : « cette structure a disparu »

1. La structure a-t-elle été **fusionnée** avec une autre ? C'est le cas le plus
   fréquent, et rien ne le montre sur la fiche : seule l'équipe data le lit,
   dans le journal des fusions (date, sens, auteur, manuel ou automatique).
2. Si le **SIRET a changé** : un SIRET cessé peut avoir été transféré vers la
   structure qui l'a absorbée. L'ancien numéro reste attaché au nouveau
   dossier — ce n'est pas une erreur de saisie.
3. Le même SIRET peut porter **plusieurs fiches** (siège, antennes, fiche
   recréée après coup). Vérifier qu'on parle bien de la même.
4. **Le membre de gouvernance a-t-il suivi ?** Une fusion de structure ne
   supprime pas le membre associé — mais quelqu'un a pu le supprimer
   séparément, juste après. Deux gestes distincts, deux auteurs possibles :
   demander la chronologie plutôt que supposer un enchaînement automatique.
5. Un identifiant nu dans la demande ? Vérifier qu'il désigne bien une
   structure et non un lieu (§ 1.2).

---

## 5. Cas de référence

Une communauté d'agglomération, deux structures :

| | Avant | Après |
|---|---|---|
| **5048** — SIRET `24310069000037`, SIRENE « Entreprise cessée » | active | `deleted_at = 2026-07-27 09:04:36` |
| **1353** — SIRET `20006864100014`, active | — | hérite du SIRET cessé et de `structure_tp_id = 5528` |

`audit.structure_merge_log` id 6053 : fusion 5048 → 1353, `SUCCESS`, le
27/07/2026 à 09:04:36, `dag_id = 'min-ui'`, `similarity_score` NULL → **fusion
manuelle**. `moved_identifiers = {"siret": "24310069000037"}`.

Deux jours plus tard, le **29/07 à 09:02:39**, le membre de gouvernance
`epci-200068641-31` (département 31, EPCI), rattaché à la structure 1353, passe
de `confirme` à `supprimer` — par un **autre compte** que celui qui a fait la
fusion (`source.min__evenements`). Aucune trace ne relie les deux gestes : les
restituer datés, dans l'ordre, sans inventer de causalité.

À signaler dans ce cas : le SIRET cessé `24310069000037` **réapparaît** sur une
structure recréée le 06/08/2026 (id 33288, autre `structure_coop_id`) — doublon
potentiel, illustration directe du § 1.3.

---

## 6. Ce qui n'est pas couvert ici

- La **politique** de déduplication (quels signaux, quels seuils, quelles
  décisions restent à prendre) : note PO
  [`fusion-structures-synthese-po.md`](../../chantiers/2013-refonte-structure/fusion-structures-synthese-po.md).
- Le cycle de vie complet d'une structure côté enrichissement (SIRENE, adresse
  canonique) : [`enrichissement-sirene-ban.md`](../sources/enrichissement-sirene-ban.md) et
  [`audit-adresse-canonique-sirene.md`](../../chantiers/1534-adresse-canonique/audit-adresse-canonique-sirene.md).
- Les **lieux** et les **personnes** :
  [`cycle-de-vie-lieux-personnes.md`](cycle-de-vie-lieux-personnes.md).
