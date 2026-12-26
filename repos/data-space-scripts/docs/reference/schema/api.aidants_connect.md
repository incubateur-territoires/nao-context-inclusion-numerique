# `api.aidants_connect` — Aidants Connect et leur structure de rattachement

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Chaque ligne de `api.aidants_connect` représente **une personne habilitée, ou l'ayant été, dans le dispositif Aidants Connect** (service qui permet à un professionnel d'effectuer des démarches en ligne pour le compte d'un usager, avec un mandat sécurisé). La vue donne, pour chaque aidant, son identifiant Aidants Connect, son identifiant dans l'entrepôt, le nombre d'accompagnements réalisés et sa structure de rattachement avec sa localisation. Elle sert au suivi territorial du dispositif par l'incubateur des territoires de l'ANCT.

Les personnes sont alimentées quotidiennement depuis l'API Aidants Connect (`aidants-connect-dag.py`) dans [`main.personne`](main.personne.md) ; les structures de rattachement proviennent des affectations d'emploi (structures administratives) et, à défaut, des lieux d'activité (lieux d'inclusion). La vue ne publie ni nom, ni prénom, ni coordonnées de la personne.

## Accès
- URL de base : `https://api.inclusion-numerique.anct.gouv.fr` (API PostgREST de l'entrepôt, cf. `docs/architecture/flux-globaux.md`) ; endpoint `GET /aidants_connect`.
- Rôle de lecture : `postgrest_anct_incub` (incubateur des territoires de l'ANCT) uniquement.
- Authentification : jeton JWT nominatif dans l'en-tête `Authorization: Bearer <JWT>`, vérifié à chaque requête (actif, non révoqué, non expiré). Les jetons sont délivrés par l'équipe Data Space.

```bash
# Aidants rattachés à une structure du département 69 ayant réalisé au moins un accompagnement
curl "https://api.inclusion-numerique.anct.gouv.fr/aidants_connect?structure_employeuse->>departement=eq.69&nb_accompagnements=gt.0" \
  -H "Authorization: Bearer <JWT>"

# Aidants d'une commune donnée (code INSEE), triés par nombre d'accompagnements décroissant
curl "https://api.inclusion-numerique.anct.gouv.fr/aidants_connect?code_insee=eq.69381&order=nb_accompagnements.desc&select=aidant_connect_id,nb_accompagnements,structure_employeuse" \
  -H "Authorization: Bearer <JWT>"
```

## Identité et clés
- Clé de lecture : `aidant_connect_id` (identifiant Aidants Connect, unique) ; `id` (identifiant de la personne dans l'entrepôt) est également unique.
- Tables sources : `main.personne` (une ligne de la vue = une personne), [`main.personne_affectations_emploi`](main.personne_affectations_emploi.md) et [`main.structure_administrative`](main.structure_administrative.md) (structure employeuse), [`main.personne_affectations_lieu`](main.personne_affectations_lieu.md) et [`main.lieu_inclusion`](main.lieu_inclusion.md) (lieu d'activité, utilisé à défaut), [`main.adresse`](main.adresse.md) (localisation).
- Filtres appliqués : toute personne ayant un identifiant Aidants Connect est retournée, **sans filtre d'activité ni de suppression** ; seules les affectations actives sont utilisées pour déterminer la structure de rattachement.
- Volumétrie indicative : ~19 000 lignes (base dev au 2026-10-22), dont ~13 000 avec une structure de rattachement et ~4 500 ayant au moins un accompagnement.

## Cycle de vie
Une ligne apparaît dès que le flux Aidants Connect crée ou rapproche une personne portant un identifiant Aidants Connect. Elle ne disparaît pas quand l'habilitation est retirée : le retrait désactive les affectations de la personne (sa structure de rattachement devient alors vide) et pose un marqueur de suppression côté personne, que la vue ne filtre pas (~6 200 lignes concernées en base dev). Une ligne ne disparaît réellement qu'en cas de fusion de doublons de personnes, la fiche perdante étant supprimée au profit de la gagnante.

Règles de rapprochement et de survivance : [`aidants-connect.md`](../sources/aidants-connect.md), [`regles-survivance.md`](../regles/regles-survivance.md), [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) (§ 1.5).

## Choix de conception
- **Pas de donnée nominative** : la vue n'expose que des identifiants techniques, un compteur et la localisation de la structure — suffisant pour un suivi territorial, sans données à caractère personnel directes.
- **Emploi d'abord, lieu d'activité ensuite** (V088) : la structure de rattachement est la structure employeuse active la plus récente ; à défaut, le lieu d'activité actif le plus récent.
- **Bascule sur le nouveau modèle** (V088, puis V123) : la structure de rattachement est désormais une structure administrative ou un lieu d'inclusion, et non plus une ligne de l'ancienne table des structures ; un consommateur qui conservait les anciens identifiants ne les retrouve pas.
- **Aucun filtre d'activité** : la vue inclut les aidants dont l'habilitation a été retirée *(intention à confirmer : historique volontaire ou filtre manquant)*.

## Liste des champs
Aucune colonne d'une vue n'est techniquement obligatoire ; « oui » signifie que la valeur est toujours renseignée du fait de la construction de la vue.

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`aidant_connect_id`](#identifiant-aidants-connect-aidant_connect_id) | entier | oui | Identifiant Aidants Connect de l'aidant |
| [`id`](#identifiant-de-la-personne-dans-lentrepôt-id) | entier | oui | Identifiant de la personne dans l'entrepôt |
| [`nb_accompagnements`](#nombre-daccompagnements-nb_accompagnements) | entier | oui | Nombre d'accompagnements réalisés |
| [`code_insee`](#code-insee-de-la-commune-de-rattachement-code_insee) | texte | non | Code INSEE de la commune de la structure de rattachement |
| [`structure_employeuse`](#structure-de-rattachement-structure_employeuse) | JSON | oui (objet) | Structure de rattachement et sa localisation |

### **Identifiant Aidants Connect** — `aidant_connect_id`
- Type : entier · Remplissage : toujours renseigné
- Alimenté par : API Aidants Connect (`aidants-connect-dag.py`) · Lien : référentiel Aidants Connect

Identifiant de l'aidant dans le système Aidants Connect. C'est la clé de rapprochement du flux : une personne n'a qu'un identifiant Aidants Connect et un identifiant n'est porté que par une personne. Utilisez-le pour croiser avec les données du dispositif. `docs/reference/api/postgrest.md` le présente comme du texte : il s'agit d'un entier.

*Exemple : `123456`*

### **Identifiant de la personne dans l'entrepôt** — `id`
- Type : entier · Remplissage : toujours renseigné
- Alimenté par : identifiant interne de la personne (`main.personne`)

Identifiant de la personne dans l'entrepôt Data Space, commun à toutes les sources (Aidants Connect, Coop, dispositif Conseiller numérique). Il permet de reconnaître une même personne d'un appel à l'autre. Il peut changer si deux fiches d'une même personne sont fusionnées.

*Exemple : `48213`*

### **Nombre d'accompagnements** — `nb_accompagnements`
- Type : entier · Remplissage : toujours renseigné · Défaut : `0` quand l'information est absente
- Alimenté par : API Aidants Connect (`aidants-connect-dag.py`), mis à jour uniquement quand Aidants Connect transmet une donnée plus récente

Nombre de démarches réalisées par l'aidant via Aidants Connect, tel que transmis par le dispositif *(périmètre exact du compteur — cumul depuis l'habilitation ou période glissante — à confirmer auprès d'Aidants Connect)*. La valeur `0` couvre à la fois « aucun accompagnement » et « information non transmise ».

*Exemple : `37`*

### **Code INSEE de la commune de rattachement** — `code_insee`
- Type : texte (5 caractères) · Remplissage : facultatif (~12 900 lignes renseignées)
- Alimenté par : adresse normalisée de la structure de rattachement (`main.adresse`) · Lien : Code officiel géographique (INSEE), Base Adresse Nationale

Code de la commune où se situe la structure de rattachement. Il est repris à l'identique dans `structure_employeuse` et figure ici en colonne pour faciliter le filtrage. Vide quand l'aidant n'a pas de structure de rattachement active ou que l'adresse de celle-ci n'est pas géocodée.

*Exemple : `69381`*

### **Structure de rattachement** — `structure_employeuse`
- Type : JSON (objet) · Remplissage : objet toujours présent, vide (`{}`) sans rattachement actif (~6 000 lignes)
- Alimenté par : affectation d'emploi active vers une structure administrative (prioritaire), à défaut affectation active à un lieu d'activité ; en cas de pluralité, la plus récemment mise à jour · Lien : SIRENE (dénomination), Base Adresse Nationale (adresse)

Objet décrivant la structure à laquelle l'aidant est rattaché. Les clés sans valeur sont omises :

| Clé | Contenu |
|---|---|
| `id` | identifiant de la structure dans l'entrepôt |
| `nom` | nom : dénomination SIRENE pour une structure administrative, nom du lieu pour un lieu d'activité |
| `adresse` | numéro, indice de répétition et libellé de voie, concaténés |
| `code_insee` | code INSEE de la commune |
| `commune` | nom de la commune |
| `departement` | code du département |

**Piège** : `id` désigne soit une structure administrative, soit un lieu d'inclusion, selon que le rattachement provient d'un emploi ou d'un lieu d'activité ; rien dans l'objet ne permet de distinguer les deux cas, et les deux séries d'identifiants peuvent se recouvrir. Ne l'utilisez pas comme clé de jointure sans précaution.

*Exemple : `{"id": 4521, "nom": "Commune de Ville-Exemple", "adresse": "1 Place de la Mairie", "code_insee": "69381", "commune": "Lyon", "departement": "69"}`*
