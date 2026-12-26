# `api.carto_region` — Nombre de lieux de médiation numérique par région

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Chaque ligne de `api.carto_region` donne, pour une région, le **nombre de lieux d'inclusion numérique** marqués visibles sur la cartographie nationale. La vue sert d'agrégat prêt à l'emploi pour afficher des compteurs territoriaux (par exemple sur la page d'accueil de la carte) sans télécharger l'ensemble des lieux. Elle est calculée à la lecture à partir du référentiel des lieux ([`main.lieu_inclusion`](main.lieu_inclusion.md)), alimenté par le fichier national (`carto-dag-import.py`), la Coop de la médiation numérique et MIN. Le droit de lecture est accordé à la cartographie nationale (dépôt `anct-cartographie-nationale/cartographie`) *(usage effectif par le site à confirmer : la documentation des flux ne cite que `GET /carto`)*.

## Accès
- URL de base : `https://api.inclusion-numerique.anct.gouv.fr` (API PostgREST de l'entrepôt, cf. `docs/architecture/flux-globaux.md`) ; endpoint `GET /carto_region`.
- Rôle de lecture : `postgrest_anct_carto` (cartographie nationale) uniquement.
- Authentification : jeton JWT nominatif dans l'en-tête `Authorization: Bearer <JWT>`, vérifié à chaque requête (actif, non révoqué, non expiré). Les jetons sont délivrés par l'équipe Data Space.

```bash
# Toutes les régions, de la plus fournie à la moins fournie
curl "https://api.inclusion-numerique.anct.gouv.fr/carto_region?order=nombre_lieux.desc" \
  -H "Authorization: Bearer <JWT>"

# Une région précise par son code
curl "https://api.inclusion-numerique.anct.gouv.fr/carto_region?code=eq.84" \
  -H "Authorization: Bearer <JWT>"
```

## Identité et clés
- Clé de lecture : `code`, code INSEE de la région (2 caractères) ; une ligne par région.
- Tables sources : `main.lieu_inclusion` (lieux), [`main.adresse`](main.adresse.md) (code INSEE de la commune du lieu), `admin.coll_terr` (rattachement commune → département → région).
- Filtres appliqués : seuls les lieux dont le drapeau `visible_pour_cartographie_nationale` vaut vrai sont comptés, à condition d'avoir une adresse dont la commune est connue du référentiel des collectivités. Une région sans aucun lieu n'apparaît pas.
- Volumétrie indicative : 18 lignes (base dev au 2026-10-22), totalisant ~19 570 lieux.

## Cycle de vie
La vue ne stocke rien : les compteurs sont recalculés à chaque appel à partir de l'état courant du référentiel des lieux. Un lieu entre dans le compte dès qu'il est marqué visible et le quitte dès qu'il est masqué. Le cycle de vie des lieux (référencement, masquage, suppression logique) est décrit dans [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) (§ 2.4).

**Écart connu avec [`api.carto`](api.carto.md)** : cette vue ne reprend pas deux des trois conditions de publication de `api.carto`. Elle compte aussi les lieux visibles **non encore référencés** dans la cartographie nationale (sans identifiant cartographie, ~730 lieux, essentiellement des lieux Coop) et les lieux visibles **supprimés logiquement** (quelques unités). La somme des compteurs (~19 570) dépasse donc le nombre de lieux réellement servis par `api.carto` (~18 850). Ces filtres ont été ajoutés à `api.carto` (V162, V167) sans être reportés ici depuis la bascule sur le référentiel des lieux (V090).

## Choix de conception
- **Agrégat calculé à la lecture** (V011, puis V090) : pas de table de compteurs à maintenir, le chiffre est toujours cohérent avec le référentiel à l'instant de l'appel.
- **Rattachement territorial par la commune de l'adresse** : la région est déduite du code INSEE de l'adresse normalisée du lieu via le référentiel des collectivités territoriales (`admin.coll_terr`), et non d'un champ saisi ; les lieux sans adresse exploitable (une dizaine) ne sont comptés nulle part.
- **Bascule sur le référentiel des lieux** (V090, refonte 2026) : le compte porte sur les lieux d'inclusion et non plus sur les structures administratives.
- **Filtre de visibilité minimal** : seul le drapeau de visibilité est appliqué (voir l'écart ci-dessus) *(alignement sur les filtres de `api.carto` à arbitrer)*.

## Liste des champs
Aucune colonne d'une vue n'est techniquement obligatoire ; « oui » signifie que la valeur est toujours renseignée du fait de la construction de la vue.

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`code`](#code-de-la-région-code) | texte | oui | Code INSEE de la région (2 caractères) |
| [`nom`](#nom-de-la-région-nom) | texte | oui | Nom de la région |
| [`nombre_lieux`](#nombre-de-lieux-nombre_lieux) | entier | oui | Nombre de lieux visibles |

### **Code de la région** — `code`
- Type : texte · Remplissage : toujours renseigné
- Alimenté par : référentiel des collectivités territoriales (`admin.coll_terr`) · Lien : Code officiel géographique (INSEE)

Code INSEE de la région (2 caractères). Le code est du texte : conservez les zéros initiaux.

Valeurs observées : `01` (Guadeloupe) | `02` (Martinique) | `03` (Guyane) | `04` (La Réunion) | `06` (Mayotte) | `11` | `24` | `27` | `28` | `32` | `44` | `52` | `53` | `75` | `76` | `84` | `93` | `94` (Corse) — les 18 régions, dont 5 d'outre-mer
*Exemple : `84`*

### **Nom de la région** — `nom`
- Type : texte · Remplissage : toujours renseigné
- Alimenté par : référentiel des collectivités territoriales (`admin.coll_terr`) · Lien : Code officiel géographique (INSEE)

Libellé officiel de la région, avec accents.

*Exemple : `Auvergne-Rhône-Alpes`*

### **Nombre de lieux** — `nombre_lieux`
- Type : entier · Remplissage : toujours renseigné (au moins 1)
- Alimenté par : calcul (comptage des lieux du référentiel)

Nombre de lieux d'inclusion numérique marqués visibles dont l'adresse se situe dans la région. Attention : ce périmètre est un peu plus large que celui de `api.carto` (voir « Cycle de vie ») ; pour un chiffre strictement égal aux lieux affichés sur la carte, comptez les lignes de `api.carto` par code INSEE.

*Exemple : `2546`*
