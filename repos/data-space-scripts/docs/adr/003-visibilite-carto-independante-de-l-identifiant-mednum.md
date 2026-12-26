# ADR-003 : La visibilité cartographique d'un lieu ne dépend plus de son identifiant mednum

**Date** : 2026-10-26
**Statut** : Accepté
**Décideurs** : équipe dataspace, équipe MIN
**Périmètre** : transverse (dataspace, min, coop ; consommateurs d'`api.carto` et de l'opendata)
**Tickets / MR** : #2166, #1855 (!1038), #1495, #1943
**Complète** : [ADR-002](002-registre-lieux-fait-foi.md)

## Contexte

`main.lieu_inclusion.structure_cartographie_nationale_id` porte aujourd'hui **deux rôles incompatibles** : identité publique du lieu sur la carte nationale, et condition de son affichage. `api.carto` (V167, l. 44 et 75) l'expose comme `id` **et** filtre sur `IS NOT NULL`.

Les deux interfaces publiques le combinent avec le drapeau de visibilité de façon **opposée** :

| Interface | Condition |
|---|---|
| `api.carto` (V167) | `carto_id IS NOT NULL` **AND** `visible` AND `deleted_at IS NULL` |
| Opendata / data.gouv (V145, l. 71-72 et 119-120) | `carto_id IS NOT NULL` **OR** `visible` |

Éteindre un lieu par le seul drapeau ne le retire donc pas de l'opendata. C'est pourquoi la désactivation nocturne des lieux absents du fichier national **vide l'identifiant** en même temps qu'elle baisse le drapeau (`etl/load/carto_integration_lieux.py`, `sql_desactiver_absents`). Ce contournement produit quatre symptômes, longtemps traités séparément :

- **la réapparition est impossible** (#2166) : l'étape de réactivation cherche la ligne par l'identifiant qu'on vient d'effacer. Mesuré le 26/10/2026 sur la base de dev/preprod — 1 032 lignes externes éteintes identifiant vidé, **0** identifiant conservé, et **384** d'entre elles ont un jumeau vivant portant un `carto_id` (même nom, même adresse) : le record est revenu et a été recréé ;
- **23 lieux masqués restent publiés** en opendata (reliquat #1943), conséquence directe du `OR` ;
- **un lieu créé dans MIN n'apparaît jamais** sur la carte faute d'identifiant (#1495) ;
- **un nouveau lieu coop attend un aller-retour complet** par mednum (publication coop → mednum-cli → fichier national → pose de l'identifiant par notre flux) avant d'exister publiquement, alors que son état est déjà correct dans le registre.

L'identifiant est par ailleurs **instable par construction** : la déduplication amont le recompose à chaque fusion et défusion (`Coop-numérique_<uuid>__France-Services_789`). #1855 a dû introduire une mémoire par segment (`main.lieu_appariement`) pour que le rapprochement survive à ces recompositions — 1 754 doublons évités sur un run. Fonder l'existence publique d'un lieu sur une clef que nous ne maîtrisons pas est la cause commune des quatre symptômes.

Analyse source : [`chantiers/2108-flux-national-lieux/analyse-mednum-cli.md`](../chantiers/2108-flux-national-lieux/analyse-mednum-cli.md).

## Décision

**On découple l'identité de la visibilité.**

1. `visible_pour_cartographie_nationale` et `deleted_at` sont la **seule** réponse à « ce lieu s'affiche-t-il publiquement ». Un lieu s'affiche sans identifiant mednum.
2. `structure_cartographie_nationale_id` redevient une **clef de corrélation** avec le fichier national, au même rang que `structure_coop_id` et la mémoire d'appariement. Elle n'est **plus jamais vidée** et n'est **plus jamais** une condition d'affichage.
3. `api.carto` expose comme `id` l'identifiant du registre (`main.lieu_inclusion.id`), qui nous appartient et ne bouge pas.
4. **Rétrocompatibilité conservée** : un lieu reste accessible par son identifiant mednum, y compris par ses identifiants **passés**, tant qu'on en ressent le besoin. L'identifiant mednum courant est exposé à côté de `id` ; la résolution s'appuie sur une mémoire d'identifiants (cf. conséquences).
5. Le filtre opendata (V145) est aligné sur celui d'`api.carto` : `AND` au lieu de `OR`.

## Alternatives envisagées

- **Correctif local** (ne plus vider l'identifiant à l'extinction, et rien d'autre) : répare la réapparition et, avec l'alignement du filtre opendata, le reliquat #1943 — mais laisse la conflation intacte, donc #1495 et l'attente des nouveaux lieux coop. Écartée comme demi-mesure : on aurait payé la migration sans lever la cause.
- **Hybride** (exposer l'identifiant mednum comme `id` quand il existe, le nôtre sinon) : évite de changer l'`id` des lieux existants, mais fait cohabiter deux natures d'identifiant dans le même champ, donc deux comportements pour les consommateurs selon l'origine du lieu. Écartée : c'est l'ambiguïté actuelle, déplacée.

## Conséquences

**Ce que la décision rend possible**

- La réapparition d'un record fonctionne sans code supplémentaire : l'identifiant n'étant plus vidé, la réactivation retrouve sa ligne. #2166 est résolu par cette décision, pas par son option A.
- Un lieu créé dans MIN (#1495) ou tout juste inscrit par la coop est publiable **immédiatement**, sans attendre mednum.
- Le reliquat #1943 disparaît avec l'alignement du filtre opendata.
- `source` et l'identifiant cessent tous deux d'être lus comme des marqueurs de propriété — ils ne l'étaient déjà plus (44 des 47 lignes `source = 'Mon Inclusion Numérique'` portent un identifiant externe, mesuré le 23/10).

**Ce que la décision impose**

- **Aucune mémoire nouvelle n'est requise.** L'accès par l'identifiant mednum courant (point 4) ne demande que la colonne `structure_cartographie_nationale_id`, et le découplage la rend *plus* fiable qu'avant puisqu'elle n'est plus vidée à l'extinction. Seul un accès par les identifiants **passés** exigerait un historique, et la décision ne le promet pas. `main.lieu_appariement` reste utile pour une raison distincte et antérieure à cet ADR — identifier un record dont l'identifiant a été recomposé en amont (1 754 doublons évités, #1855) — sans que le découplage y change quoi que ce soit.
- **L'index `lieu_inclusion_carto_id_ukey` change de justification, pas de forme.** Il garantit aujourd'hui trois choses à la fois : l'unicité de l'`id` publié par `api.carto`, l'arbitrage de qui apparaît sur la carte quand deux lignes se disputent un identifiant (c'est lui qui impose le « retirer avant de poser » des étapes 0b et 0c), et la non-ambiguïté de la corrélation avec le fichier national. Après le découplage, l'unicité de l'`id` publié est acquise par la clef primaire du registre, et l'arbitrage d'affichage passe au drapeau. Il ne reste que la troisième : l'index protège une **recherche**, plus une identité ni une visibilité. Même définition, périmètre réduit.
- **Un identifiant n'est plus jamais libéré**, puisque l'extinction ne le vide plus. L'ordre « retirer avant de poser » des transferts explicites (0b, 0c) reste donc nécessaire, et l'INSERT de l'étape 3 ne doit jamais viser un identifiant déjà porté — y compris par une ligne supprimée. Le code le fait déjà : `id_by_carto` est calculé sans filtre sur `deleted_at`, ce qui écarte le record et le laisse se rattacher par l'étape 1 au lieu de naître. C'est précisément le mécanisme par lequel la réapparition se répare.
- **Prévenir les consommateurs** d'`api.carto` et de l'opendata du changement de nature de l'`id`. Le site de la carte garde sa propre copie des données et la recharge par cycles (~5 h), ce qui laisse de la marge, mais l'opendata est consommée hors de notre vue. ⚠️ Ce délai de ~5 h n'est plus exact — voir l'amendement du 2026-10-30 en fin de document.
- **La part applicative** (MIN et la coop publient un lieu sans identifiant mednum) relève des dépôts d'application : un ADR MIN lié reste à écrire, selon la règle de périmètre du [README](README.md).
- **Le sort des 1 032 lignes déjà déréférencées** reste à trancher : leur identifiant est perdu, seule la mémoire d'appariement peut en récupérer une partie, et les 384 doublons déjà créés demandent un dédoublonnage. Instruit dans #2166.
- La doc de référence à mettre à jour : § 2.4 de [`regles/cycle-de-vie-lieux-personnes.md`](../reference/regles/cycle-de-vie-lieux-personnes.md) (apparition / disparition par interface) et [`sources/cartographie-nationale.md`](../reference/sources/cartographie-nationale.md).

## Mise en œuvre

| Point de la décision | Livré par |
|---|---|
| 5. filtre opendata aligné (`AND`), `id` du registre, `id_cartographie_nationale` | **V187** (!1041), 26/10/2026 |
| 1 et 3. `api.carto` : visibilité seule, `id` du registre, `id_cartographie_nationale` | **V192** (#2166), 27/10/2026 |
| 2. l'identifiant n'est plus jamais vidé | `sql_desactiver_absents`, même passe que V192 |
| 4. rétrocompatibilité par l'identifiant mednum courant | colonne `id_cartographie_nationale` des deux interfaces |

Effets mesurés le 27/10/2026 **sur la base de développement** : `api.carto`
18 908 → **19 617** lignes (**+709**, tous des lieux coop visibles que mednum
n'avait jamais référencés), 0 identifiant vide, 19 617 identifiants distincts.
⚠️ Ces chiffres sont ceux de la base de développement, et non ceux de la
production — voir l'amendement du 2026-10-30 en fin de document pour les valeurs
réelles. La réapparition est prouvée par
`tests/carto/test_reapparition.py`, qui enchaîne deux runs.

**Reste ouvert** : le sort des **1 078** lignes externes déjà déréférencées (0 a
conservé son identifiant — le découplage ne vaut que pour l'avenir) et le
dédoublonnage des paires déjà créées. Et la part applicative côté MIN et coop,
qui relève d'un ADR MIN encore à écrire.

**Signal de réexamen** : si l'écosystème mednum impose de revenir à son identifiant comme identité publique, cet ADR est remplacé et la mémoire d'identifiants devient le point d'entrée de la rétrocompatibilité inverse.
## Amendements

La décision de cet ADR n'est pas modifiée. Les entrées ci-dessous corrigent des
éléments de fait que le code ou la production ont depuis dépassés, conformément à
la règle du [README](README.md) : ce qui ne se réécrit pas, c'est la décision.

### 2026-10-30 — les effets mesurés étaient ceux de la base de développement

La section « Mise en œuvre » annonçait `api.carto` 18 908 → 19 617 lignes (+709)
comme l'effet de la bascule. Ces valeurs ont été mesurées sur la base de
développement et étiquetées comme l'effet attendu, ce qu'elles n'étaient pas.

Effet réel en production, V192 appliquée le 2026-10-29 (`Current version
191.20261027` → `Migrating to 192.20261027`, 1 migration appliquée) :

| | avant | après |
|---|---|---|
| lignes servies par `api.carto` | **18 595** | **19 306** |
| dont sans identifiant mednum | 0 | **711** |
| identifiants vides | — | 0 |
| identifiants distincts | — | 19 306 |

L'effet est donc de **+711**, et non de +709. L'écart avec la mesure de
développement vient de l'écart de contenu entre les deux bases, pas d'un
comportement différent de la migration.

Leçon retenue, et c'est elle qui justifie cet amendement plus que les deux unités
d'écart : un ordre de grandeur mesuré en développement ne doit jamais être publié
sans son origine, sous peine d'être relu comme une mesure de production.

### 2026-10-30 — le délai de rafraîchissement de la carte n'est plus de ~5 h

La section « Ce que la décision impose » s'appuyait, pour juger de la marge
laissée aux consommateurs, sur un rechargement de la copie du front « par cycles
(~5 h) ». Ce délai décrivait l'état antérieur à #2027.

Depuis, le DAG `carto-cache-reset-lieux-modifies` tourne toutes les 10 minutes en
production et déclenche un reset du cache dès qu'un lieu a été modifié, avec un
intervalle minimal de 5 minutes entre deux resets. La borne haute observable est
donc de l'ordre de 10 à 15 minutes, et non de 5 heures.

Cela ne change pas la décision : la marge laissée aux consommateurs d'`api.carto`
est seulement plus courte que l'ADR ne le supposait, ce qui va dans le sens de la
prévention qu'il demande. Le point reste entier pour l'opendata, consommée hors de
notre vue.
