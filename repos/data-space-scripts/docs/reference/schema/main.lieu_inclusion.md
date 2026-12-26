# `main.lieu_inclusion` — Registre des lieux d'inclusion numérique

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle

Une ligne de `main.lieu_inclusion` représente **un lieu physique où le public peut être accueilli et accompagné dans ses usages numériques** : médiathèque, France Services, espace public numérique, centre social, permanence d'une association… C'est le **registre des lieux** de l'entrepôt, la pièce centrale du modèle : il attribue à chaque lieu un identifiant public stable et rassemble, sur une même ligne, les identifiants que lui donnent ses différentes sources.

Le registre est alimenté par trois écrivains :

- le **fichier national de la cartographie de la médiation numérique** (agrégé par l'outil mednum-cli), importé chaque nuit par le DAG `carto-dag-import.py` ;
- l'**application Coop de la médiation numérique**, qui écrit en temps réel chaque création ou modification de lieu à la fois dans sa propre table et dans le registre (« double écriture ») ;
- l'application **Mon Inclusion Numérique (MIN)**, où les gestionnaires (préfectures, départements, structures) corrigent, masquent ou suppriment des lieux.

Depuis octobre 2026 (ticket SEPT #2102, [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md)), **le registre fait foi pour tous** : la cartographie nationale (via [`api.carto`](api.carto.md)), l'export open data (`opendata.lieux_mednum`, `opendata.lieux_geojson`), MIN, l'agent conversationnel Nao (`llm.lieu_inclusion`) **et l'application Coop elle-même** lisent cette table.

Les règles complètes du cycle de vie sont décrites dans [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) (version sans jargon : [`cycle-de-vie-lieux-personnes-support.md`](../regles/cycle-de-vie-lieux-personnes-support.md)).

## Identité et clés

- Clé primaire : `id` (entier attribué automatiquement)
- Clés uniques :
  - `structure_cartographie_nationale_id` (contrainte `lieu_inclusion_carto_id_ukey`) — identifiant du lieu dans la cartographie nationale ;
  - `structure_coop_id` (contrainte `lieu_inclusion_structure_coop_id_ukey`) — identifiant du lieu dans la Coop ;
  - `old_main_structure_id` (contrainte `lieu_inclusion_old_main_structure_id_ukey`) — trace de migration.
- Clés étrangères :
  - `adresse_id` → `main.adresse.id`
- Aucune clé étrangère n'est posée vers le schéma `coop` : le lien avec `coop.lieu_inclusion` passe par la valeur de `structure_coop_id`, sans contrainte entre schémas.
- Objets qui pointent vers le registre (par valeur, sans clé étrangère déclarée) : `main.lieu_appariement.lieu_id`, [`main.personne_affectations_lieu`](main.personne_affectations_lieu.md) (vue), [`main.lieu_divergences_coop`](main.lieu_divergences_coop.md) (vue). Les activités Coop (`coop.activites.structure_id`) s'y rattachent par `structure_coop_id`.
- Volumétrie indicative : ~24 900 lignes, dont ~24 800 non supprimées (base dev au 2026-10-22). Parmi elles, ~18 950 portent un identifiant cartographie, ~12 900 un identifiant Coop, ~8 000 les deux ; ~18 850 sont exposées sur la cartographie nationale.

## Cycle de vie

**Naissance.** Une ligne naît de trois façons :

1. la **double écriture Coop** crée la ligne quand un médiateur déclare un nouveau lieu dans la Coop (ou « adopte » une ligne existante qui décrit le même lieu, pour éviter un doublon) ;
2. le **DAG cartographie** crée une ligne pour tout record du fichier national qui ne correspond à aucun lieu connu (ni par identifiant cartographie, ni par identifiant Coop) ; la ligne naît visible ;
3. **MIN** peut créer un lieu ; il reste hors de la carte tant qu'aucun référencement ne lui attribue d'identifiant cartographie.

Par ailleurs, le DAG `lieu-appariement-dag.py` comporte encore une étape qui inscrit au registre, avec une ligne d'identité minimale, tout lieu Coop actif qui n'y figure pas *(à confirmer : la règle documentée depuis SEPT #2102 et [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md) prévoit au contraire que ces cas soient seulement signalés, sans inscription d'office)*.

**Mise à jour.** On distingue deux familles de champs (doctrine « l'état d'un lieu n'est pas une donnée », SEPT #1950) :

- les **données** descriptives (nom, adresse, horaires, services, contact…) suivent la règle « le plus frais gagne » : chaque source date ses changements dans sa propre colonne (`updated_at_carto`, `updated_at_coop`, `updated_at_min`) et le fichier national n'écrase les données d'un lieu que si sa date de mise à jour est strictement plus récente que `updated_at`. Aucune source n'est supérieure aux autres. Les lignes Coop ne sont jamais réécrites par le fichier national ;
- l'**état** (`visible_pour_cartographie_nationale`, `deleted_at`) est une décision de gestion : il appartient à la Coop et à MIN. Le fichier national ne pilote l'état que des lignes « externes » que personne n'a jamais gérées (ni identifiant Coop, ni édition MIN) : présent au fichier = visible, absent = masqué et déréférencé.

**Disparition.** Aucun traitement courant ne supprime physiquement une ligne. Un lieu « disparaît » d'une interface parce qu'il ne passe plus un filtre de lecture :

- `deleted_at` renseigné (suppression logique, posée par la Coop ou MIN) ;
- `visible_pour_cartographie_nationale` à faux (masquage) ;
- `structure_cartographie_nationale_id` absent (lieu non référencé sur la carte).

La seule exception est la **fusion de lieux côté Coop**, qui supprime le lieu perdant dans la Coop et en informe le registre par une suppression logique. Une vérification quotidienne en lecture seule (`verification-coherence-lieux-coop-dag.py`) signale les lieux Coop absents du registre et les lignes du registre dont le lieu Coop n'existe plus ; elle ne corrige rien (l'entrepôt constate sans corriger, [DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md)).

Règles d'affichage par interface : [`cycle-de-vie-lieux-personnes.md` § 2.4](../regles/cycle-de-vie-lieux-personnes.md#24-apparition-disparition-interface-par-interface).

## Choix de conception

- **Reprendre le standard LaMednum et le compléter par un registre d'identités** : les attributs descriptifs du lieu (nom, adresse, typologie, services, publics, frais, modalités, horaires, contact…) reprennent les champs et les listes de valeurs du [schéma de données des lieux de médiation numérique](https://lamednum.coop/schema-de-donnees-des-lieux-de-mediation-numerique-2/) ; l'entrepôt y ajoute ce que le standard ne couvre pas : un identifiant public interne, les clés de chaque source, l'appariement entre sources, l'état (visibilité, suppression) et une date de fraîcheur par source.
- **Un identifiant public interne, des clés de source à côté** : `id` est l'identifiant stable du lieu dans l'entrepôt ; `structure_cartographie_nationale_id` et `structure_coop_id` sont des clés d'appariement, uniques mais facultatives, qui peuvent apparaître, être déplacées ou disparaître sans que le lieu change d'identité. Un lieu peut être « pur cartographie », « pur Coop » ou « mixte » (les deux clés sur la même ligne).
- **Sens de fusion : l'identifiant cartographie va vers la ligne Coop** (SEPT #1724, août 2026) : quand un record du fichier national correspond à la fois à une ligne par son identifiant cartographie et à une autre ligne par son identifiant Coop, c'est la **ligne Coop qui reçoit l'identifiant cartographie** ; l'autre ligne le perd et, n'étant plus alimentée, est masquée. La ligne Coop est conservée parce que les médiateurs, leurs activités et leurs accompagnements y sont rattachés.
- **Un lieu n'est pas une structure** : le lieu physique d'accueil (`main.lieu_inclusion`) est distinct de l'entité légale qui emploie ou porte les médiateurs ([`main.structure_administrative`](main.structure_administrative.md), identifiée par son SIRET). Il n'existe **pas de lien direct** entre les deux depuis V123 (suppression de la table d'association, jugée trop peu fiable) : le lien passe par les personnes (employées par une structure, affectées à un lieu). Le lieu ne porte donc pas de SIRET de référence.
- **Un registre matérialisé plutôt qu'une vue calculée** (V153 → V162 → V163) : en août 2026, le lieu a brièvement été servi par une vue d'union calculée à la volée depuis la Coop ; en septembre 2026, l'équipe a choisi de revenir à une table unique, lue et écrite par tous, plus simple à faire évoluer et à protéger.
- **Le registre fait foi, aucun traitement n'écrit à la place d'une application** ([DS-ADR-002](../../adr/002-registre-lieux-fait-foi.md), V184, V185) : chaque application (Coop, MIN) écrit et signe ses propres modifications ; l'ancien réalignement nocturne du registre sur la Coop a été supprimé, et l'entrepôt ne fait plus que signaler les incohérences.
- **Pas de suppression physique, un état explicite** (V138) : la suppression est logique (`deleted_at`), pour conserver l'historique des personnes, activités et statistiques rattachées au lieu.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-du-lieu-id) | entier | oui (automatique) | Identifiant public du lieu dans l'entrepôt |
| [`old_main_structure_id`](#ancien-identifiant-de-structure-old_main_structure_id) | entier | non | Trace de migration depuis l'ancienne table des structures |
| [`nom`](#nom-du-lieu-nom) | texte | oui | Nom du lieu |
| [`adresse_id`](#adresse-adresse_id) | entier | non | Adresse normalisée du lieu |
| [`structure_cartographie_nationale_id`](#identifiant-cartographie-nationale-structure_cartographie_nationale_id) | texte | non | Identifiant du lieu dans la cartographie nationale |
| [`visible_pour_cartographie_nationale`](#visible-sur-la-cartographie-nationale-visible_pour_cartographie_nationale) | booléen | non | Le lieu doit-il apparaître sur la carte ? |
| [`fiche_acces_libre`](#fiche-acceslibre-fiche_acces_libre) | texte | non | Lien vers la fiche Acceslibre |
| [`presentation_resume`](#présentation-courte-presentation_resume) | texte | non | Présentation courte |
| [`presentation_detail`](#présentation-détaillée-presentation_detail) | texte | non | Présentation détaillée |
| [`horaires`](#horaires-horaires) | texte | non | Horaires d'ouverture |
| [`prise_rdv`](#prise-de-rendez-vous-prise_rdv) | texte | non | Lien de prise de rendez-vous |
| [`itinerance`](#itinérance-itinerance) | liste | non | Lieu fixe et/ou itinérant |
| [`services`](#services-services) | liste | non | Services proposés |
| [`modalites_acces`](#modalités-daccès-modalites_acces) | liste | non | Comment accéder au service |
| [`modalites_accompagnement`](#modalités-daccompagnement-modalites_accompagnement) | liste | non | Formes d'accompagnement |
| [`publics_specifiquement_adresses`](#publics-spécifiquement-adressés-publics_specifiquement_adresses) | liste | non | Publics ciblés |
| [`prise_en_charge_specifique`](#prise-en-charge-spécifique-prise_en_charge_specifique) | liste | non | Prises en charge spécifiques |
| [`frais_a_charge`](#frais-à-charge-frais_a_charge) | liste | non | Gratuité ou coût |
| [`formations_labels`](#formations-et-labels-formations_labels) | liste | non | Formations et labels (liste fermée) |
| [`autres_formations_labels`](#autres-formations-et-labels-autres_formations_labels) | liste de textes | non | Autres formations et labels (texte libre) |
| [`dispositif_programmes_nationaux`](#dispositifs-et-programmes-nationaux-dispositif_programmes_nationaux) | liste | non | Dispositifs et programmes nationaux |
| [`typologies`](#typologies-typologies) | liste | non | Typologie de la structure d'accueil |
| [`contact`](#contact-public-du-lieu-contact) | JSON | non | Coordonnées publiques du lieu |
| [`mediateurs_en_activite`](#nombre-de-médiateurs-en-activité-obsolète-mediateurs_en_activite) | entier | non | Compteur obsolète de médiateurs |
| [`emplois`](#nombre-demplois-obsolète-emplois) | entier | non | Compteur obsolète d'emplois |
| [`source`](#source-des-données-source) | texte | non | Dernier producteur des données |
| [`edited_by`](#dernier-écrivain-edited_by) | texte | non | Dernier écrivain technique |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création de la ligne |
| [`structure_coop_id`](#identifiant-coop-structure_coop_id) | identifiant (UUID) | non | Identifiant du lieu dans la Coop |
| [`import_warnings`](#alertes-dimport-import_warnings) | JSON | non | Alertes d'import |
| [`updated_at_carto`](#fraîcheur-cartographie-updated_at_carto) | horodatage | non | Fraîcheur côté cartographie |
| [`updated_at_coop`](#fraîcheur-coop-updated_at_coop) | horodatage | non | Fraîcheur côté Coop |
| [`updated_at_min`](#fraîcheur-min-updated_at_min) | horodatage | non | Fraîcheur côté MIN |
| [`updated_at`](#fraîcheur-toutes-sources-updated_at) | horodatage | calculé | Fraîcheur toutes sources |
| [`complement_adresse`](#complément-dadresse-complement_adresse) | texte | non | Complément d'adresse propre au lieu |
| [`siret_a_l_enrichissement`](#siret-déclaré-à-la-création-siret_a_l_enrichissement) | texte | non | SIRET déclaré à la création dans la Coop |
| [`nom_usage`](#nom-dusage-nom_usage) | texte | non | Nom d'usage saisi dans la Coop |
| [`deleted_at`](#date-de-suppression-deleted_at) | horodatage | non | Date de suppression logique |

### **Identifiant du lieu\*** — `id`
- Type : entier · Remplissage : obligatoire, attribué automatiquement par la base (séquence)
- Alimenté par : la base à l'insertion · Lien : aucun référentiel externe

Identifiant **public et stable** du lieu dans l'entrepôt. Il ne change jamais, même si le lieu change d'identifiant dans la cartographie ou la Coop. C'est la clé à utiliser pour toute jointure interne (affectations de personnes, activités, appariements). Il n'est pas exposé par `api.carto`, qui publie l'identifiant cartographie.

*Exemple : `48213`*

### Ancien identifiant de structure — `old_main_structure_id`
- Type : entier · Remplissage : facultatif
- Alimenté par : migration de mai 2026 (V074) · Lien : ancienne table `main.structure` (supprimée)

Colonne d'audit de la refonte 2026 : identifiant de la ligne de l'ancienne table des structures dont le lieu est issu (correspondance un pour un). Renseignée pour ~16 500 lieux créés avant la refonte, vide pour les lieux plus récents. Elle n'a plus d'usage fonctionnel et a vocation à être supprimée.

*Exemple : `10734`*

### **Nom du lieu\*** — `nom`
- Type : texte · Remplissage : obligatoire
- Alimenté par : `carto-dag-import.py`, double écriture Coop, MIN · Lien : champ `nom` du standard LaMednum

Règle propre à l'entrepôt : arbitré selon « le plus frais gagne » entre les sources. Lorsque `nom_usage` est renseigné, c'est lui que publie la cartographie nationale.

*Exemple : Médiathèque de la Ville-Exemple*

### Adresse — `adresse_id`
- Type : entier (référence vers `main.adresse`) · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py` (adresse du fichier national), double écriture Coop (via la fonction de résolution d'adresse de l'entrepôt), MIN · Lien : champs `adresse`, `code_postal`, `code_insee`, `commune`, `latitude`, `longitude` du standard LaMednum, portés par [`main.adresse`](main.adresse.md)

Le lieu ne stocke pas son adresse en clair : il pointe vers une adresse normalisée partagée de `main.adresse` (plusieurs lieux, ou un lieu et une structure, peuvent partager la même adresse). Les coordonnées géographiques publiées par `api.carto` sont celles de cette adresse. Une dizaine de lieux n'ont pas d'adresse résolue ; ils restent tolérés.

*Exemple : `91022`*

### Identifiant cartographie nationale — `structure_cartographie_nationale_id`
- Type : texte · Remplissage : facultatif · Unique
- Alimenté par : `carto-dag-import.py` · Lien : champ `id` du standard LaMednum (identifiant mednum-cli)

Identifiant du lieu dans le fichier national de la cartographie. C'est la valeur publiée comme `id` par `api.carto` et l'export open data. Il est construit par mednum-cli sous la forme `<Source>_<identifiant chez la source>` ; quand mednum-cli fusionne des doublons venus de plusieurs sources, l'identifiant devient **composite**, ses segments étant séparés par `__` (par exemple un segment Coop suivi d'un segment France Services). Un identifiant composite peut donc changer d'une nuit à l'autre : c'est pourquoi la mémoire durable du rapprochement vit dans [`main.lieu_appariement`](main.lieu_appariement.md), indexée par segment.

Règles propres à l'entrepôt :

- un lieu sans cet identifiant n'apparaît pas sur la cartographie nationale, même s'il est déclaré visible ;
- pour un lieu externe (ni Coop, ni géré dans MIN), l'identifiant est retiré si le record disparaît du fichier national ;
- pour un lieu Coop ou géré dans MIN, il est conservé même si le lieu est masqué ou absent du fichier ;
- en cas de doublon entre une ligne cartographie et une ligne Coop, l'identifiant est transféré vers la ligne Coop (voir « Choix de conception »).

*Exemple : `France-Services_1234` ou `Coop-numérique_0f3c2a1e-1111-4a2b-9c3d-123456789abc__France-Services_1234`*

### Visible sur la cartographie nationale — `visible_pour_cartographie_nationale`
- Type : booléen · Remplissage : facultatif (3 lignes sans valeur)
- Alimenté par : Coop (choix du médiateur), MIN (choix du gestionnaire), `carto-dag-import.py` pour les seuls lieux externes · Lien : aucun champ équivalent dans le standard

Champ d'**état**, pas de donnée : indique si le lieu doit être publié sur la cartographie nationale. Pour un lieu géré dans la Coop ou dans MIN, c'est la décision de l'humain qui le gère ; le fichier national ne peut ni l'allumer ni l'éteindre. Pour un lieu externe, il vaut vrai tant que le lieu est présent au fichier national.

Un lieu apparaît sur `api.carto` si et seulement si : identifiant cartographie présent **et** ce drapeau à vrai **et** `deleted_at` vide.

Valeurs possibles : `true` | `false` | vide
*Exemple : `true`*

### Fiche Acceslibre — `fiche_acces_libre`
- Type : texte (URL) · Remplissage : facultatif (rare : ~400 lieux)
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `fiche_acces_libre` du standard LaMednum

*Exemple : `https://acceslibre.beta.gouv.fr/app/00-ville-exemple/a/bibliotheque-mediatheque/erp/mediatheque-ville-exemple/`*

### Présentation courte — `presentation_resume`
- Type : texte · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `presentation_resume` du standard LaMednum

*Exemple : Accompagnement gratuit aux démarches en ligne et à l'usage du smartphone.*

### Présentation détaillée — `presentation_detail`
- Type : texte · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `presentation_detail` du standard LaMednum

*Exemple : La médiathèque propose des ateliers collectifs chaque mercredi et des rendez-vous individuels sur demande.*

### Horaires — `horaires`
- Type : texte · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `horaires` du standard LaMednum (format OpenStreetMap `opening_hours`)

*Exemple : `Mo-Fr 09:00-12:00,14:00-17:30; Sa 09:00-12:00`*

### Prise de rendez-vous — `prise_rdv`
- Type : texte (URL) · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `prise_rdv` du standard LaMednum

*Exemple : `https://rdv.exemple.fr/mediatheque-ville-exemple`*

### Itinérance — `itinerance`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `itinerance` du standard LaMednum

Règle commune à toutes les listes du registre : une liste vide `{}` et une valeur absente sont **équivalentes** (V166) ; la Coop écrit des listes vides, l'historique porte des valeurs absentes.

Valeurs possibles : `Fixe` | `Itinérant`
*Exemple : `{Fixe}`*

### Services — `services`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `services` du standard LaMednum

Les valeurs hors liste sont refusées par la base (type énuméré, V122).

Valeurs possibles : `Aide aux démarches administratives` | `Maîtrise des outils numériques du quotidien` | `Insertion professionnelle via le numérique` | `Utilisation sécurisée du numérique` | `Parentalité et éducation avec le numérique` | `Loisirs et créations numériques` | `Compréhension du monde numérique` | `Accès internet et matériel informatique` | `Acquisition de matériel informatique à prix solidaire`
*Exemple : `{"Aide aux démarches administratives","Maîtrise des outils numériques du quotidien"}`*

### Modalités d'accès — `modalites_acces`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `modalites_acces` du standard LaMednum

Valeurs possibles : `Se présenter` | `Téléphoner` | `Contacter par mail` | `Prendre un RDV en ligne` | `Ce lieu n'accueille pas de public` | `Envoyer un mail avec une fiche de prescription`
*Exemple : `{"Se présenter","Téléphoner"}`*

### Modalités d'accompagnement — `modalites_accompagnement`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `modalites_accompagnement` du standard LaMednum

Valeurs possibles : `En autonomie` | `Accompagnement individuel` | `Dans un atelier collectif` | `À distance`
*Exemple : `{"Accompagnement individuel","Dans un atelier collectif"}`*

### Publics spécifiquement adressés — `publics_specifiquement_adresses`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `publics_specifiquement_adresses` du standard LaMednum

Valeurs possibles : `Jeunes` | `Étudiants` | `Familles et/ou enfants` | `Seniors` | `Femmes`
*Exemple : `{Seniors}`*

### Prise en charge spécifique — `prise_en_charge_specifique`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `prise_en_charge_specifique` du standard LaMednum

Valeurs possibles : `Surdité` | `Handicaps moteurs` | `Handicaps mentaux` | `Illettrisme` | `Langues étrangères (anglais)` | `Langues étrangères (autres)` | `Déficience visuelle`
*Exemple : `{Illettrisme}`*

### Frais à charge — `frais_a_charge`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `frais_a_charge` du standard LaMednum

Valeurs possibles : `Gratuit` | `Gratuit sous condition` | `Payant`
*Exemple : `{Gratuit}`*

### Formations et labels — `formations_labels`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `formations_labels` du standard LaMednum

Valeurs possibles : `Formé à « Mon Espace Santé »` | `Formé à « DUPLEX » (illettrisme)` | `Arnia/MedNum BFC (Bourgogne-Franche-Comté)` | `Collectif ressources et acteurs réemploi (Normandie)` | `Fabriques de Territoire` | `Les Éclaireurs du numérique (Drôme)` | `Mes Papiers (Métropole de Lyon)` | `ORDI 3.0` | `SUD LABS (PACA)` | `Étapes numériques (La Poste)`
*Exemple : `{"Fabriques de Territoire"}`*

### Autres formations et labels — `autres_formations_labels`
- Type : liste de textes libres · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `autres_formations_labels` du standard LaMednum

*Exemple : `{"Label numérique départemental"}`*

### Dispositifs et programmes nationaux — `dispositif_programmes_nationaux`
- Type : liste de valeurs fermées · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `dispositif_programmes_nationaux` du standard LaMednum

Le registre ne porte que les dispositifs **déclarés**. `Conseillers numériques` n'y est jamais recopié ([DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md)) : il est calculé par la vue [`main.lieu_dispositifs`](main.lieu_dispositifs.md), que doit lire tout consommateur qui veut les dispositifs effectifs d'un lieu (carte, open data, MIN).

Valeurs possibles : `Aidants Connect` | `Bibliothèques numérique de référence` | `Certification PIX` | `Conseillers numériques` | `Emmaüs Connect` | `France Services` | `Grande école du numérique` | `La Croix Rouge` | `Point d'accès numérique CAF` | `Promeneurs du net` | `Relais numérique (Emmaüs Connect)`
*Exemple : `{"France Services","Conseillers numériques"}`*

### Typologies — `typologies`
- Type : liste de valeurs fermées · Remplissage : facultatif (~19 500 lieux renseignés)
- Alimenté par : `carto-dag-import.py`, Coop, MIN · Lien : champ `typologie` du standard LaMednum (codes du référentiel des typologies de structures partagé avec Data Inclusion)

Valeurs possibles : la liste fermée des codes du standard, par exemple `BIB` (bibliothèque, médiathèque), `CCAS`, `EPN`, `FT` (France Travail), `MUNI` (mairie), `TIERS_LIEUX`, `ASSO`, `Autre`… (92 codes au total ; liste complète dans le type énuméré `main.typologie`).
*Exemple : `{BIB,EPN}`*

### Contact public du lieu — `contact`
- Type : JSON · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py`, double écriture Coop, MIN · Lien : champs `telephone`, `courriels`, `site_web` du standard LaMednum

Coordonnées **du lieu**, et non d'une personne. L'objet peut porter trois clés : `telephone` (texte), `site_web` (texte) et `courriels` (objet). Dans `courriels`, seule la clé `email` correspond à l'adresse publique du lieu et est publiée par `api.carto` et l'open data ; d'autres clés héritées d'anciens imports (`mail_gestionnaire`, `referent_hierarchique`, `mail_2`) existent sur quelques centaines de lignes et ne sont **pas publiées**, car elles peuvent désigner une personne.

À ne pas confondre avec le contact de `main.structure_administrative`, qui contient des référents nommés.

*Exemple : `{"telephone": "+33100000000", "courriels": {"email": "contact@mediatheque-exemple.fr"}, "site_web": "https://mediatheque-exemple.fr"}`*

### Nombre de médiateurs en activité (obsolète) — `mediateurs_en_activite`
- Type : entier · Remplissage : facultatif
- Alimenté par : plus alimenté depuis V185 (SEPT #2102) · Lien : aucun

Ancien compteur du nombre de médiateurs Coop actifs sur le lieu. **N'est plus maintenu** : la valeur présente est figée à sa dernière mise à jour. Le nombre de médiateurs se calcule désormais à la lecture depuis les données Coop (voir `llm.lieu_inclusion`). La colonne est conservée car l'application MIN la référence encore. Ne pas l'utiliser.

*Exemple : `3`*

### Nombre d'emplois (obsolète) — `emplois`
- Type : entier · Remplissage : facultatif (pratiquement toujours vide)
- Alimenté par : plus alimenté depuis V158 · Lien : aucun

Ancien compteur d'emplois rattachés au lieu. Un compteur d'emplois relève de l'employeur (la structure administrative), pas du lieu : la colonne est vide pour les lieux Coop depuis V158 et n'a plus de consommateur. Ne pas l'utiliser.

*Exemple : vide*

### Source des données — `source`
- Type : texte · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py` (source déclarée par mednum-cli), double écriture Coop (`Coop numérique`), MIN (`Mon Inclusion Numérique`) · Lien : champ `source` du standard LaMednum

Nomme le **dernier producteur des données affichées**, pas un propriétaire du lieu : le fichier national la réécrit s'il repasse plus frais, la Coop aussi lorsqu'un médiateur enregistre le lieu. MIN ne la modifie que lors d'une écriture de données, jamais lors d'un masquage ou d'une suppression.

Valeurs observées les plus fréquentes : `Coop numérique` | `dora` | `France Services` | `SIILAB` | `france-travail` | `RhinOcc` | `Hinaura` | `Mednum BFC` | `Paris` | `Paca` | `Mon Inclusion Numérique` | … (une trentaine de valeurs ; ~4 400 lignes sans valeur, héritées de la migration)
*Exemple : `France Services`*

### Dernier écrivain — `edited_by`
- Type : texte · Remplissage : facultatif
- Alimenté par : chaque écrivain se signe · Lien : aucun

Identifie le dernier traitement ou la dernière application ayant écrit la ligne. Utile pour l'audit et pour interpréter les écarts avec la Coop (`main.lieu_divergences_coop`).

Valeurs observées : `carto` | `coop` | `min` | `app_python` | `sonum` | `id-poste` | `update_conum_siret_divergences.py` (les trois dernières sont des traces de traitements ponctuels ou historiques)
*Exemple : `carto`*

### Date de création — `created_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif · Défaut : date et heure d'insertion
- Alimenté par : la base · Lien : aucun

Date d'insertion de la ligne dans l'entrepôt (les plus anciennes datent de juillet 2025, date de reprise de l'historique). Ce n'est pas la date d'ouverture du lieu.

*Exemple : `2026-03-14 09:12:45`*

### Identifiant Coop — `structure_coop_id`
- Type : identifiant (UUID) · Remplissage : facultatif · Unique
- Alimenté par : double écriture Coop ; `carto-dag-import.py` peut le reconnaître dans un identifiant cartographie composite · Lien : `coop.lieu_inclusion.id` (application Coop de la médiation numérique)

Identifiant du lieu dans l'application Coop. Sa présence fait de la ligne un **lieu Coop** : ses données ne viennent plus que de la Coop et de MIN (jamais du fichier national), et son état (visibilité, suppression) est décidé par les médiateurs ou les gestionnaires. C'est aussi la clé par laquelle les médiateurs et leurs activités sont rattachés au lieu.

Le nom historique (« structure ») vient de la Coop, où les lieux étaient autrefois des « structures » ; il désigne bien un lieu.

*Exemple : `0f3c2a1e-1111-4a2b-9c3d-123456789abc`*

### Alertes d'import — `import_warnings`
- Type : JSON · Remplissage : facultatif (une soixantaine de lignes)
- Alimenté par : `carto-dag-import.py` · Lien : aucun

Journal des anomalies détectées à l'import, indexé par `carto:<date et heure du run>`. Chaque entrée porte un `code`, un `level` et un `message`. Seul code observé : `unknown_coop_id` (le fichier national a transmis un identifiant Coop inconnu de l'entrepôt).

*Exemple : `{"carto:2026-08-06T23:11:13": {"code": "unknown_coop_id", "level": "warn", "coop_id": "0f3c2a1e-…", "message": "carto a injecté un nouveau lieu avec un coop_id inconnu en base"}}`*

### Fraîcheur cartographie — `updated_at_carto`
- Type : horodatage · Remplissage : facultatif
- Alimenté par : `carto-dag-import.py` · Lien : champ `date_maj` du standard LaMednum

Date du dernier changement métier réel provenant du fichier national ; c'est la `date_maj` annoncée par la source, pas la date du traitement.

*Exemple : `2026-09-30 00:00:00`*

### Fraîcheur Coop — `updated_at_coop`
- Type : horodatage · Remplissage : facultatif
- Alimenté par : double écriture Coop · Lien : aucun

Date du dernier changement fait dans la Coop. ⚠️ Les valeurs antérieures au 08/07/2026 sont peu fiables : ~12 000 lieux ont reçu une mise à jour de masse sans changement réel les 6 et 7 juillet 2026.

*Exemple : `2026-10-02 15:41:07`*

### Fraîcheur MIN — `updated_at_min`
- Type : horodatage · Remplissage : facultatif (~60 lignes)
- Alimenté par : MIN · Lien : aucun

Date de la dernière écriture faite dans MIN (données ou état). Sa présence fait de la ligne un **lieu géré dans MIN** : le fichier national continue de lui fournir des données plus fraîches, mais ne pilote plus sa visibilité.

*Exemple : `2026-10-15 10:03:22`*

### Fraîcheur toutes sources — `updated_at`
- Type : horodatage · Remplissage : calculé par la base (colonne générée)
- Alimenté par : calcul `plus grande valeur de updated_at_carto, updated_at_coop, updated_at_min` (V116) · Lien : champ `date_maj` du standard LaMednum

Personne n'écrit cette colonne. Elle sert de garde de fraîcheur : le fichier national n'écrase les données que si sa date est strictement plus récente. `api.carto` publie `updated_at`, à défaut `created_at`, comme date de mise à jour. Effet de bord connu : un masquage ou une suppression dans MIN fait aussi avancer cette date.

*Exemple : `2026-10-15 10:03:22`*

### Complément d'adresse — `complement_adresse`
- Type : texte · Remplissage : facultatif
- Alimenté par : Coop, MIN · Lien : champ `complement_adresse` du standard LaMednum

Porté par le lieu et non par `main.adresse`, car l'adresse normalisée est partagée entre plusieurs lieux et structures alors que le bâtiment ou l'étage est propre au lieu.

*Exemple : Bâtiment B, 2e étage*

### SIRET déclaré à la création — `siret_a_l_enrichissement`
- Type : texte (14 chiffres) · Remplissage : facultatif (rare)
- Alimenté par : Coop · Lien : répertoire SIRENE (INSEE)

SIRET saisi par le médiateur à la création du lieu dans la Coop. C'est une **déclaration**, utile pour un enrichissement ou un rapprochement, pas un rattachement : le lieu n'a pas de SIRET de référence, le SIRET appartient à la structure administrative.

*Exemple : `12345678900012`*

### Nom d'usage — `nom_usage`
- Type : texte · Remplissage : facultatif (~500 lieux)
- Alimenté par : Coop · Lien : aucun champ équivalent dans le standard

Nom sous lequel le lieu est connu du public, lorsqu'il diffère de son nom officiel (V121). Cas typique : la Coop aligne `nom` sur la dénomination SIRENE et conserve l'ancien nom, destiné au public, dans `nom_usage`. Depuis V175, `api.carto` publie `nom_usage` à la place de `nom` lorsqu'il est renseigné.

*Exemple : L'Espace numérique du quartier*

### Date de suppression — `deleted_at`
- Type : horodatage · Remplissage : facultatif · NULL = lieu actif
- Alimenté par : Coop (suppression ou fusion d'un lieu), MIN (suppression par un gestionnaire) · Lien : aucun

Suppression logique (V138) : le lieu est conservé avec ses rattachements (personnes, activités, statistiques) mais disparaît de la carte, de l'open data et des listes de lieux actifs. Le fichier national ne rallume jamais un lieu supprimé. Une suppression faite dans MIN sur un lieu Coop tient tant qu'aucun médiateur ne réenregistre le lieu dans la Coop.

*Exemple : `2026-09-18 11:20:00`*
