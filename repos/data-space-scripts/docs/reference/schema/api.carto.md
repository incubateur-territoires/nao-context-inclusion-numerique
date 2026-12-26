# `api.carto` — Lieux de médiation numérique publiés sur la cartographie nationale

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Chaque ligne de `api.carto` représente **un lieu d'inclusion numérique publié sur la cartographie nationale** : un endroit où le public peut être accompagné dans ses usages numériques (médiathèque, France Services, centre social, association…). La vue est la « photo » publique du référentiel des lieux de l'entrepôt : elle lit uniquement la table [`main.lieu_inclusion`](main.lieu_inclusion.md) (plus son adresse normalisée et ses médiateurs visibles), sans recalcul ni arbitrage propre.

Le référentiel qu'elle expose est alimenté par le fichier national de la médiation numérique (`carto-dag-import.py`), par l'application de la Coop de la médiation numérique (double écriture en temps réel) et par l'application Mon Inclusion Numérique (MIN). La vue est servie en lecture par PostgREST (`GET /carto`) et consommée par :

- le site de la **cartographie nationale** (dépôt `anct-cartographie-nationale/cartographie`), qui en garde une copie rechargée par cycles ;
- **Data Inclusion**, qui la reprend dans son propre catalogue des services d'inclusion ;
- l'incubateur des territoires de l'ANCT *(accès à rétablir, voir « Accès »)*.

Les colonnes suivent, autant que possible, le [standard « lieux de médiation numérique » de LaMednum](https://schema.data.gouv.fr/LaMednum/standard-mediation-num/) publié sur schema.data.gouv.fr. Cette vue est un **contrat public** : toute suppression, tout renommage ou tout changement de type de colonne casse les consommateurs ci-dessus.

## Accès
- URL de base : celle de l'API PostgREST de l'entrepôt, `https://api.inclusion-numerique.anct.gouv.fr` (configuration de la cartographie nationale, cf. `docs/architecture/flux-globaux.md`) ; endpoint `GET /carto`. La documentation OpenAPI (Swagger) est disponible sans authentification à la racine `/`.
- Rôles de lecture : `postgrest_anct_carto` (cartographie nationale) et `postgrest_anct_data_incl` (Data Inclusion). `docs/reference/api/postgrest.md` mentionne aussi `postgrest_anct_incub` (incubateur ANCT), mais ce droit n'existe plus en base : il n'a pas été reposé lors de la recréation de la vue par V162.
- Authentification : jeton JWT nominatif par consommateur, transmis dans l'en-tête `Authorization: Bearer <JWT>` ; le jeton est vérifié à chaque requête (actif, non révoqué, non expiré). Les jetons sont délivrés par l'équipe Data Space.
- Pagination et filtres : syntaxe standard PostgREST (`select`, `limit`, `offset`, `order`, opérateurs `eq`, `in`, `cs`…). Les champs JSON se filtrent avec la flèche `->>`.

```bash
# Lieux de la commune de code INSEE 69123, avec quelques colonnes seulement
curl "https://api.inclusion-numerique.anct.gouv.fr/carto?adresse->>code_insee=eq.69123&select=id,nom,adresse,latitude,longitude,services" \
  -H "Authorization: Bearer <JWT>"

# Lieux proposant l'aide aux démarches administratives et gratuits, 100 par page
curl "https://api.inclusion-numerique.anct.gouv.fr/carto?services=cs.%7B%22Aide%20aux%20d%C3%A9marches%20administratives%22%7D&frais_a_charge=cs.%7BGratuit%7D&limit=100&offset=0" \
  -H "Authorization: Bearer <JWT>"
```

## Identité et clés
- Clé de lecture : `id` (identifiant du lieu dans la cartographie nationale, unique dans la vue).
- Tables sources : `main.lieu_inclusion` (une ligne de la vue = une ligne de cette table), [`main.adresse`](main.adresse.md) (adresse normalisée BAN et coordonnées), [`main.personne_visibilite_carto`](main.personne_visibilite_carto.md) (médiateurs publiables, une ligne par couple personne × lieu).
- Filtres appliqués : un lieu est publié si, et seulement si, les trois conditions suivantes sont réunies :
  1. il est référencé dans la cartographie nationale (`structure_cartographie_nationale_id` renseigné) ;
  2. son drapeau de visibilité `visible_pour_cartographie_nationale` vaut vrai ;
  3. il n'est pas supprimé (`deleted_at` vide — filtre appliqué à toutes les origines depuis V167).

  Les médiateurs ne sont listés que si la règle de visibilité des personnes les autorise (colonne `expose` de `main.personne_visibilite_carto`, voir [`mediateurs`](#médiateurs-publiables-du-lieu-mediateurs)). Un lieu sans médiateur publiable reste publié.
- Volumétrie indicative : ~18 850 lignes (base dev au 2026-10-22), dont ~6 500 portent au moins un médiateur.

## Cycle de vie
La vue ne stocke rien : un lieu apparaît ou disparaît dès que l'une des trois conditions ci-dessus change dans `main.lieu_inclusion`. Aucune suppression physique n'a lieu dans les flux courants : « disparaître de la carte » signifie presque toujours ne plus passer un des filtres (lieu masqué, supprimé logiquement ou déréférencé). La seule exception est la fusion de deux lieux, qui supprime la fiche perdante.

- **Données** du lieu (nom, adresse, horaires, services, contact…) : arbitrage « le plus frais gagne » entre fichier national, Coop et MIN, une valeur renseignée n'étant jamais écrasée par un vide.
- **État** du lieu (visibilité, suppression) : décision de gestion réservée aux outils où un humain gère le lieu (Coop pour les médiateurs, MIN pour les gestionnaires). Le fichier national ne pilote l'état que des lieux que personne n'a jamais gérés : présent au fichier = publié, absent = masqué et déréférencé.
- **Délai d'affichage** : le site de la cartographie nationale recharge sa copie par cycles ; une modification visible dans l'entrepôt peut mettre jusqu'à ~5 h à apparaître sur la carte.

Règles complètes : [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) (§ 1.3, § 2.4) et, pour les médiateurs, [`visibilite-api-carto-20260914.md`](../regles/visibilite-api-carto-20260914.md).

## Choix de conception
- **Alignement sur le standard LaMednum, pourquoi et jusqu'où** : les noms de colonnes et les listes de valeurs reprennent le standard « lieux de médiation numérique » afin que la cartographie nationale, Data Inclusion et les réutilisateurs lisent les mêmes données qu'en opendata, sans table de traduction. L'alignement s'arrête à la forme JSON propre à l'API : l'adresse est un objet structuré, les listes sont des tableaux et non des chaînes séparées par `|`, `pivot` n'est plus renseigné, et une colonne hors standard (`mediateurs`) est ajoutée. Voir la table de correspondance ci-dessous.
- **Lecture pure du référentiel** : la vue ne fait plus aucun arbitrage entre sources (V162, SEPT #1724) — tout est tranché à l'écriture dans `main.lieu_inclusion`, ce qui garantit que la carte, MIN et l'opendata montrent la même chose. Ce registre fait foi pour tous, Coop comprise ([DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md)).
- **Le nom d'usage prime** : `nom` publie le nom d'usage saisi par la Coop ou MIN quand il existe, sinon le nom du lieu (V175, SEPT #1996) — sans quoi la raison sociale SIRENE remplacerait le nom destiné au public.
- **Suppression filtrée pour toutes les origines** (V167, SEPT #1950) : l'état d'un lieu appartient aux outils de gestion, un lieu supprimé dans la Coop ou MIN disparaît de la carte même si le fichier national le contient encore.
- **Visibilité des médiateurs formalisée à part** (V165, SEPT #1940) : la règle « qui peut être affiché » vit dans `main.personne_visibilite_carto` et est testée par une spécification exécutable ; `api.carto` n'y ajoute que les critères de lieu. Le courriel publié est l'adresse professionnelle, jamais une adresse personnelle (V170).
- **Pas de téléphone de médiateur** (V204, #2431) : le numéro du compte Coop remonte de ProConnect et est souvent personnel ; des médiateurs se plaignaient de le voir publié sans l'avoir choisi. Seul le téléphone d'accueil du lieu (`telephone`) est publié.
- **Pas de SIRET publié** (`pivot` constant, #1711) : le SIRET appartient à la structure administrative et non au lieu ; un même lieu peut être rattaché à plusieurs structures.

## Liste des champs
Les champs définis par le standard ne sont pas redécrits ici : reportez-vous à la [documentation du standard LaMednum sur schema.data.gouv.fr](https://schema.data.gouv.fr/LaMednum/standard-mediation-num/). La table ci-dessous indique, pour chaque colonne de `api.carto`, le champ correspondant du standard et l'écart éventuel. Les colonnes qui s'écartent du standard ou n'y figurent pas ont une fiche détaillée plus bas.

Aucune colonne d'une vue n'est techniquement « obligatoire » ; la colonne *Toujours renseigné* indique ce que garantissent les filtres de la vue.

| Colonne `api.carto` | Type | Toujours renseigné | Champ du standard | Écart ou transformation |
|---|---|---|---|---|
| [`id`](#identifiant-cartographie-nationale-id) | texte | oui | `id` | Identifiant de la cartographie nationale, préfixé par l'origine (voir fiche). |
| [`pivot`](#identifiant-siret-ou-rna-non-publié-pivot) | texte (14) | oui | `pivot` | Valeur constante `00000000000000` : le SIRET n'est pas publié. |
| [`nom`](#nom-du-lieu-nom) | texte | oui | `nom` | Nom d'usage s'il existe, sinon nom du lieu. |
| [`adresse`](#adresse-du-lieu-adresse) | JSON | oui (objet) | `adresse`, `commune`, `code_postal`, `code_insee` | Objet structuré regroupant quatre champs plats du standard ; ajoute `numero_voie` et `repetition`. `complement_adresse` absent. |
| `latitude` | décimal | non (6 lieux sans coordonnées) | `latitude` | Conforme (WGS84), issue de l'adresse normalisée. |
| `longitude` | décimal | non | `longitude` | Conforme (WGS84), issue de l'adresse normalisée. |
| [`typologie`](#typologie-du-lieu-typologie) | liste de valeurs | non | `typologie` | Tableau au lieu d'une chaîne séparée par `\|` ; même nomenclature. |
| `telephone` | texte | non | `telephone` | Conforme ; numéros au format international (`+33…`). |
| [`courriels`](#courriels-du-lieu-courriels) | texte | non | `courriels` | Conforme (séparateur `\|`) ; reconstruit à partir du contact du lieu. |
| `site_web` | texte | non | `site_web` | Conforme. |
| `horaires` | texte | non | `horaires` | Conforme (syntaxe OpenStreetMap). |
| `presentation_resume` | texte | non | `presentation_resume` | Conforme. |
| `presentation_detail` | texte | non | `presentation_detail` | Conforme. |
| [`source`](#origine-de-la-donnée-source) | texte | non | `source` | Origine dans le fichier national ; vide pour quelques lieux. |
| [`itinerance`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `itinerance` | Tableau au lieu d'une chaîne séparée par `\|`. |
| [`date_maj`](#date-de-dernière-mise-à-jour-date_maj) | horodatage | oui | `date_maj` | Horodatage (et non date seule) ; valeur sentinelle `1970-01-01` possible. |
| [`services`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `services` | Tableau. |
| [`publics_specifiquement_adresses`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `publics_specifiquement_adresses` | Tableau. |
| [`prise_en_charge_specifique`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `prise_en_charge_specifique` | Tableau. |
| [`frais_a_charge`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `frais_a_charge` | Tableau. |
| [`dispositif_programmes_nationaux`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `dispositif_programmes_nationaux` | Tableau. |
| [`formations_labels`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `formations_labels` | Tableau. |
| [`autres_formations_labels`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de textes | non | `autres_formations_labels` | Tableau de textes libres. |
| [`modalites_acces`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `modalites_acces` | Tableau. |
| [`modalites_accompagnement`](#listes-de-valeurs-itinerance-services-publics_specifiquement_adresses-prise_en_charge_specifique-frais_a_charge-dispositif_programmes_nationaux-formations_labels-autres_formations_labels-modalites_acces-modalites_accompagnement) | liste de valeurs | non | `modalites_accompagnement` | Tableau. |
| `prise_rdv` | texte | non | `prise_rdv` | Conforme (lien de prise de rendez-vous). |
| [`mediateurs`](#médiateurs-publiables-du-lieu-mediateurs) | JSON | non | — | Hors standard : médiateurs publiables du lieu. |
| — | — | — | `structure_parente` | Absent de la vue. |
| — | — | — | `fiche_acces_libre` | Absent de la vue. |
| — | — | — | `complement_adresse` | Absent de la vue (le complément existe dans le référentiel mais n'est pas exposé). |

### **Identifiant cartographie nationale** — `id`
- Type : texte · Remplissage : toujours renseigné (condition de publication)
- Alimenté par : `structure_cartographie_nationale_id` du lieu, attribué lors du référencement dans le fichier national (`carto-dag-import.py`) · Lien : champ `id` du standard LaMednum

Identifiant stable du lieu dans la cartographie nationale, unique dans la vue : c'est la clé à utiliser pour suivre un lieu d'une lecture à l'autre. Il est préfixé par l'origine du lieu dans le fichier national (par exemple `Coop-numérique_`, `France-Services_`, `dora_`, `SIILAB_`), suivi de l'identifiant attribué par cette origine (souvent un UUID). Ne déduisez pas l'origine du préfixe : utilisez la colonne `source`. Un lieu créé dans la Coop ou dans MIN qui n'est pas encore référencé dans le fichier national n'a pas d'`id` et n'est donc pas publié. L'identifiant interne de l'entrepôt (`main.lieu_inclusion.id`) n'est pas exposé.

*Exemple : `Coop-numérique_3f2a9c1e-0000-4000-8000-123456789abc`*

### **Identifiant SIRET ou RNA (non publié)** — `pivot`
- Type : texte (14 caractères) · Remplissage : toujours renseigné, valeur constante
- Alimenté par : constante dans la vue · Lien : champ `pivot` du standard LaMednum

Le standard prévoit ici le SIRET ou le RNA de la structure qui porte le lieu. L'entrepôt n'y publie plus que la valeur conventionnelle `00000000000000` (#1711) : un lieu n'a pas de SIRET propre, il est rattaché à une ou plusieurs structures administratives qui, elles, en ont un. La colonne est conservée pour ne pas casser les consommateurs qui l'attendent.

Valeurs possibles : `00000000000000`
*Exemple : `00000000000000`*

### **Nom du lieu** — `nom`
- Type : texte · Remplissage : toujours renseigné en pratique
- Alimenté par : `nom_usage` du lieu s'il est renseigné, sinon `nom` (V175) · Lien : champ `nom` du standard LaMednum

Nom destiné au public. Le nom d'usage, saisi par les médiateurs dans la Coop ou par les gestionnaires dans MIN, prime sur le nom du lieu, qui peut provenir de la dénomination officielle d'une structure. Ce choix évite de publier une raison sociale (« Commune de… », « Association… ») à la place du nom connu des habitants.

*Exemple : `Médiathèque de la Ville-Exemple`*

### **Adresse du lieu** — `adresse`
- Type : JSON (objet) · Remplissage : objet toujours présent, clés éventuellement vides
- Alimenté par : `main.adresse`, adresse normalisée via la Base Adresse Nationale · Lien : champs `adresse`, `commune`, `code_postal`, `code_insee` du standard LaMednum ; Base Adresse Nationale

Là où le standard prévoit quatre champs plats, l'API regroupe l'adresse dans un objet comportant les clés suivantes :

| Clé | Contenu | Correspondance standard |
|---|---|---|
| `numero_voie` | numéro dans la voie (entier) | partie de `adresse` |
| `repetition` | indice de répétition (`bis`, `ter`…) | partie de `adresse` |
| `nom_voie` | libellé de la voie | partie de `adresse` |
| `code_postal` | code postal | `code_postal` |
| `commune` | nom de la commune | `commune` |
| `code_insee` | code officiel géographique de la commune | `code_insee` |

Pour reconstituer le champ `adresse` du standard, concaténez `numero_voie`, `repetition` et `nom_voie`. Les clés sans valeur sont présentes avec la valeur `null`. Le complément d'adresse (bâtiment, étage) n'est pas exposé. L'adresse est partagée entre lieux et structures et normalisée : elle peut différer légèrement de la saisie d'origine.

*Exemple : `{"numero_voie": 12, "repetition": null, "nom_voie": "Rue de l'Exemple", "code_postal": "69001", "commune": "Lyon", "code_insee": "69381"}`*

### **Typologie du lieu** — `typologie`
- Type : liste de valeurs (tableau) · Remplissage : facultatif (~3 600 lieux sans typologie)
- Alimenté par : `typologies` du lieu (fichier national, Coop, MIN) · Lien : champ `typologie` du standard LaMednum (nomenclature des typologies de structures de Data Inclusion)

Mêmes codes que le standard, mais livrés sous forme de tableau JSON, alors que le standard les sérialise en une chaîne séparée par `|`. Un lieu peut avoir plusieurs typologies.

Valeurs possibles : `ACI` | `ACIPHC` | `AFPA` | `AI` | `ASE` | `ASSO` | `ASSO_CHOMEUR` | `Autre` | `AVIP` | `BIB` | `CAARUD` | `CADA` | `CAF` | `CAP_EMPLOI` | `CAVA` | `CC` | `CCAS` | `CCONS` | `CD` | `CDAS` | `CFP` | `CHRS` | `CHU` | `CIAS` | `CIDFF` | `CITMET` | `CMP` | `CMS` | `CPAM` | `CPH` | `CS` | `CSAPA` | `CSC` | `DEETS` | `DEPT` | `DIPLP` | `E2C` | `EA` | `EATT` | `EI` | `EITI` | `ENM` | `EPCI` | `EPI` | `EPIDE` | `EPN` | `ES` | `ESAT` | `ESS` | `ETTI` | `EVS` | `FABLAB` | `FABRIQUE` | `FAIS` | `FT` | `GEIQ` | `HUDA` | `LA_POSTE` | `MDE` | `MDH` | `MDEF` | `MDPH` | `MDS` | `MJC` | `ML` | `MQ` | `MSA` | `MSAP` | `MUNI` | `OACAS` | `ODC` | `OF` | `OIL` | `OPCS` | `PAD` | `PENSION` | `PI` | `PIJ_BIJ` | `PIMMS` | `PJJ` | `PLIE` | `PREF` | `PREVENTION` | `REG` | `RELAIS_LECTURE` | `RESSOURCERIE` | `RFS` | `RS_FJT` | `SCP` | `SPIP` | `TIERS_LIEUX` | `UDAF` (liste fermée en base)
*Exemple : `["BIB", "EPN"]`*

### **Courriels du lieu** — `courriels`
- Type : texte · Remplissage : facultatif (~9 700 lieux renseignés)
- Alimenté par : contact du lieu (`main.lieu_inclusion.contact`, sous-objet `courriels`) · Lien : champ `courriels` du standard LaMednum

Adresses électroniques **du lieu** (accueil, adresse générique), concaténées avec le séparateur `|` comme dans le standard. Elles ne doivent pas être confondues avec les courriels des médiateurs, publiés séparément dans [`mediateurs`](#médiateurs-publiables-du-lieu-mediateurs) et soumis à leur propre règle de visibilité. L'ordre des adresses n'est pas garanti.

*Exemple : `accueil@mediatheque-exemple.fr|numerique@ville-exemple.fr`*

### **Origine de la donnée** — `source`
- Type : texte · Remplissage : facultatif (~150 lieux sans origine)
- Alimenté par : `source` du lieu ; fixée par le fichier national, ou `Mon Inclusion Numérique` pour un lieu édité dans MIN · Lien : champ `source` du standard LaMednum

Producteur de la fiche dans l'écosystème du fichier national (réseau régional, collectivité, plateforme). L'origine d'un lieu peut changer au fil des éditions : depuis 2026, MIN pose sa propre origine sur les lieux qu'elle modifie.

Valeurs observées (liste ouverte) : `Coop numérique` | `France Services` | `dora` | `SIILAB` | `france-travail` | `RhinOcc` | `Hinaura` | `Mednum BFC` | `Conseil Départemental de la Charente-Maritime` | `Loire Atlantique` | `Paris` | `Manche` | `Res-in` | `fredo` | `Paca` | `Francil-in` | `Numi` | `Hérault` | `Les Landes` | `Grand Paris Sud` | `Mon Inclusion Numérique` | `Conseil départemental des Vosges` | `MIEC` | `Mulhouse` | `Vendée`
*Exemple : `Coop numérique`*

### **Date de dernière mise à jour** — `date_maj`
- Type : horodatage (sans fuseau horaire) · Remplissage : toujours renseigné
- Alimenté par : date du dernier changement métier réel du lieu, toutes sources confondues, à défaut sa date de création · Lien : champ `date_maj` du standard LaMednum (qui attend une date)

Depuis la refonte du référentiel, cette date ne bouge que lors d'une modification réelle des données du lieu (elle est calculée comme la plus récente des dates de mise à jour par source : fichier national, Coop, MIN). Elle est livrée avec l'heure ; tronquez-la pour obtenir la date du standard. **Piège** : ~590 lieux portent la valeur sentinelle `1970-01-01 00:00:00`, à lire comme « date inconnue » et non comme une mise à jour en 1970 *(origine de cette valeur à confirmer)*.

*Exemple : `2026-10-19T13:37:10.811`*

### **Listes de valeurs** — `itinerance`, `services`, `publics_specifiquement_adresses`, `prise_en_charge_specifique`, `frais_a_charge`, `dispositif_programmes_nationaux`, `formations_labels`, `autres_formations_labels`, `modalites_acces`, `modalites_accompagnement`
<a id="listes-de-valeurs"></a>
- Type : liste de valeurs (tableau JSON) ; `autres_formations_labels` est une liste de textes libres · Remplissage : facultatif
- Alimenté par : colonnes homonymes de `main.lieu_inclusion` · Lien : champs homonymes du standard LaMednum

Le sens et les valeurs de ces champs sont ceux du standard. Seule la forme change : chaque champ est un **tableau JSON** au lieu d'une chaîne dont les valeurs sont séparées par `|`. Les valeurs sont contrôlées en base par des listes fermées identiques à celles du standard (sauf `autres_formations_labels`, libre). Un tableau vide et une valeur `null` signifient tous deux « non renseigné ». Pour filtrer, utilisez l'opérateur de contenance PostgREST `cs` (voir « Accès »).

*Exemple : `"services": ["Aide aux démarches administratives", "Maîtrise des outils numériques du quotidien"]`, `"itinerance": ["Fixe"]`*

Exception : `dispositif_programmes_nationaux` reçoit en plus la valeur `Conseillers numériques`, **calculée** (V197, lue depuis V198 dans [`main.lieu_dispositifs`](main.lieu_dispositifs.md).`dispositifs_publics`), quand le lieu affiche au moins un conseiller numérique en poste dans `mediateurs`. Les dispositifs déclarés sont conservés. C'est ce qui allume le logo et le filtre « Conseillers numériques » de la cartographie.

### **Médiateurs publiables du lieu** — `mediateurs`
- Type : JSON (tableau d'objets) · Remplissage : facultatif (~6 500 lieux en portent au moins un)
- Alimenté par : `main.personne_visibilite_carto` (personnes rattachées au lieu par leur lieu d'activité déclaré dans la Coop, filtrées par la règle de visibilité) · Lien : aucun champ du standard

Colonne propre à l'API, absente du standard et de l'export opendata. Elle liste les médiateurs numériques qui exercent sur le lieu **et** acceptent d'être affichés. Un médiateur n'y figure que si son lieu d'activité est actif, son compte Coop existe, il ne s'est pas masqué dans la Coop et, s'il est conseiller numérique, il a un emploi actif ; un aidant Aidants Connect actif ou un autre médiateur déclaré dans la Coop figure sans condition d'emploi (règle détaillée dans [`visibilite-api-carto-20260914.md`](../regles/visibilite-api-carto-20260914.md)).

Chaque objet comporte les clés `prenom`, `nom`, `label`, `email` ; les clés sans valeur sont omises. Aucun téléphone de médiateur n'est publié depuis V204 (10/12/2026) : la clé `telephone` a été retirée ; pour joindre le lieu, utiliser son téléphone d'accueil (colonne `telephone`). `label` est un tableau parmi `Conseiller Numerique` | `Aidant Connect` | `Médiateur numérique` ; `Conseiller Numerique` est réservé aux conseillers en poste dans le dispositif (contrat non rompu, V196), un ancien conseiller étant `Médiateur numérique`. Le courriel est l'adresse professionnelle du médiateur (adresse de connexion Coop, à défaut courriel professionnel du dispositif Conseiller numérique), jamais une adresse personnelle (V170).

**Données à caractère personnel** : ces informations concernent des personnes physiques. Elles sont publiées avec leur accord (choix de visibilité dans la Coop) pour permettre la prise de contact, mais ne doivent pas être réutilisées à d'autres fins ni rediffusées hors de la finalité de la cartographie. Aucun exemple réel n'est donné ici.

*Exemple (fictif) : `[{"prenom": "Prénom", "nom": "Nom", "label": ["Conseiller Numerique"], "email": "prenom.nom@exemple.fr"}]`*
