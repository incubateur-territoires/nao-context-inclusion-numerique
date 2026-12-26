# `main.personne` — Personnes (médiateurs, conseillers numériques, aidants Connect)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle
Une ligne de `main.personne` représente **une personne physique** qui exerce une activité d'inclusion numérique : médiatrice ou médiateur numérique inscrit sur la Coop de la médiation numérique, conseillère ou conseiller numérique (dispositif CoNum), aidante ou aidant habilité Aidants Connect. C'est la **table pivot** des personnes : elle porte l'identité commune et un identifiant par système amont, ce qui permet de reconnaître qu'un même professionnel connu de plusieurs dispositifs est une seule et même personne.

Elle est alimentée par trois écrivains : l'import Aidants Connect (`aidants-connect-dag.py`), l'import des postes de conseillers numériques (`schema-idPoste.py`) et, depuis août 2026, l'application Coop elle-même (création à la demande). La détection et la fusion des doublons sont assurées par `personne-reconciliation-dag.py`.

Elle est consommée par Mon Inclusion Numérique (MIN, via la vue `min.personne_enrichie`), par la cartographie nationale (via `main.personne_visibilite_carto` puis [`api.carto`](api.carto.md)), par l'agent conversationnel Nao (via `llm.personne`, identité masquée) et par la Coop (lecture).

> **Données à caractère personnel.** Cette table contient des noms, prénoms, adresses électroniques et numéros de téléphone de personnes physiques. Elle n'est **jamais exposée telle quelle** : l'accès est réservé aux rôles techniques de l'entrepôt, de MIN et de la Coop. Les niveaux d'exposition sont précisés colonne par colonne.

## Identité et clés
- Clé primaire : `id`
- Clés uniques : `coop_id` (contrainte `personne_coop_id_ukey`), `cn_pg_id` (`personne_cn_pg_id_ukey`), `conseiller_numerique_id` (`personne_conseiller_numerique_id_ukey`), `aidant_connect_id` (`personne_aidant_connect_id_ukey`) — chacune autorise plusieurs `NULL`
- Clés étrangères : aucune sortante. Tables qui pointent vers `main.personne.id` : `main.personne_affectations_emploi.personne_id`, `main.contrat.personne_id`, `main.poste.personne_id`, `main.formation.personne_id` (suppression en cascade)
- Index complémentaires : `(nom, prenom)` et un index trigramme sur « prénom nom » (recherche approchante, détection de doublons)
- Volumétrie indicative : ~26 000 lignes (base dev au 2026-10-22)

## Cycle de vie
**Naissance.** Une personne naît lorsqu'une source la rencontre pour la première fois sans pouvoir la rattacher à une ligne existante :
- l'import Aidants Connect crée la ligne sur la base de l'identifiant d'aidant (`aidant_connect_id`) ;
- l'import des postes CoNum la crée sur la base de l'identifiant officiel du conseiller (`cn_pg_id`) ;
- l'application Coop la crée (ou la retrouve, y compris par adresse électronique lorsque le `coop_id` n'est pas encore posé) au moment où elle en a besoin.

**Mise à jour.** Chaque source ne met à jour que ses propres champs et tient son propre horodatage (`updated_at_ac`, `updated_at_idposte`, `updated_at_coop`), afin qu'un passage d'une source ne masque pas la fraîcheur d'une autre. Les règles de priorité champ par champ (« qui gagne quand deux sources se contredisent ») sont décrites dans [`regles-survivance.md`](../regles/regles-survivance.md#entité-personne-mainpersonne).

**Suppression.** Aucun flux courant ne supprime physiquement une personne. Il existe un marquage de suppression logique (`deleted_at`, `deleted_by`) qui est **un marqueur posé par une source**, pas un état de la personne : il ne signifie pas que la personne a cessé son activité (voir [`deleted_at`](#marqueur-de-suppression-deleted_at)). L'activité réelle se lit dans les tables satellites : [`main.personne_affectations_emploi`](main.personne_affectations_emploi.md) (emploi actif ou non), `main.personne_affectations_lieu` (présence en lieu), [`main.contrat`](main.contrat.md) (rupture de contrat CoNum).

**Fusion.** Seule exception à la règle « rien n'est supprimé » : lorsque deux lignes désignent la même personne, la ligne perdante est supprimée après transfert de ses rattachements vers la gagnante, et l'opération est journalisée dans un journal d'audit. Voir [Réconciliation d'identité](#réconciliation-didentité-entre-sources) ci-dessous.

Référence complète : [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) (§ 1.5 et § 3).

### Réconciliation d'identité entre sources
Une même personne peut être connue de la Coop, du dispositif Conseiller numérique et d'Aidants Connect. Le rapprochement repose sur **quatre identifiants, un par système amont**, chacun unique dans la table :

| Identifiant | Système amont |
|---|---|
| `coop_id` | compte utilisateur Coop |
| `cn_pg_id` | identifiant officiel du conseiller numérique (même valeur côté Coop et côté fichier des postes CoNum) |
| `conseiller_numerique_id` | identifiant du conseiller numérique tel que transmis par la Coop |
| `aidant_connect_id` | identifiant de l'aidant dans Aidants Connect |

Trois mécanismes complémentaires réunissent ces identifiants sur une seule ligne :
1. **Adoption à l'écriture** : quand une source reconnaît une personne par un identifiant qu'elle connaît, elle peut poser les autres identifiants qu'elle détient, à condition que la place soit libre et qu'aucune autre ligne ne les porte déjà (jamais d'écrasement, jamais de collision).
2. **Rapprochement par adresse électronique** côté application Coop, lorsque le compte Coop n'est pas encore relié.
3. **Fusion automatique quotidienne** (`personne-reconciliation-dag.py`) des paires dites *complémentaires* : nom et prénom identiques après normalisation (sans approximation), emploi actif dans la même structure administrative des deux côtés, aucun identifiant en double entre les deux lignes, et paire non ambiguë. La ligne gagnante est celle qui porte le plus d'identifiants. Les doublons *au sein d'une même source* (deux comptes distincts du même système) ne sont pas fusionnés par l'entrepôt : ils sont signalés pour correction à la source.

Règles détaillées : [`regles-survivance.md`](../regles/regles-survivance.md) (sections « Entité PERSONNE » et « Fusion de doublons ») et [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) § 3.1.

## Choix de conception
- **Un pivot, un identifiant par source** : plutôt qu'une table par dispositif, une seule ligne par personne porte les identifiants de chaque système amont, tous uniques — c'est le socle du rapprochement inter-sources (V004).
- **Un horodatage par source** : `updated_at_ac`, `updated_at_coop`, `updated_at_idposte` s'ajoutent au `updated_at` global, car chaque import comparait sa fraîcheur à un horodatage que les autres sources faisaient avancer sans changement réel (V058, V064).
- **Les attributs Coop sont lus en direct, plus copiés** : depuis août 2026, la visibilité choisie par le médiateur, son rôle de médiateur et ses coordonnées Coop ne sont plus recopiés dans cette table ; ils sont lus en temps réel dans le schéma `coop`, schéma propre de l'application Coop dans la même base ([DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md)). Les colonnes `is_visible`, `is_mediateur`, `is_coordinateur` et la clé `coop` du champ `contact` sont donc des **copies figées** à la mi-août 2026 pour la part Coop. La règle de visibilité sur la carte est portée par la vue [`main.personne_visibilite_carto`](main.personne_visibilite_carto.md) (V164, V165).
- **Le cycle de vie est porté par les satellites** : l'activité d'une personne ne se lit pas sur cette table mais sur ses affectations d'emploi et de lieu et sur ses contrats ; `deleted_at` n'est qu'un marqueur par source (V171).
- **Contact organisé par source** : le champ `contact` range les coordonnées sous une clé par source, pour qu'aucune source n'efface celles d'une autre (V046).
- **Rôle technique `edited_by`** : chaque écriture est signée par la source ou, à défaut, par le rôle de connexion à la base (V026).

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-id) | entier | oui | Identifiant interne de la personne |
| [`prenom`](#prénom-prenom) | texte | non | Prénom (donnée personnelle) |
| [`nom`](#nom-nom) | texte | non | Nom de famille (donnée personnelle) |
| [`contact`](#coordonnées-contact) | JSON | non | Coordonnées rangées par source (donnée personnelle) |
| [`aidant_connect_id`](#identifiant-aidants-connect-aidant_connect_id) | entier | non | Identifiant Aidants Connect |
| [`conseiller_numerique_id`](#identifiant-conseiller-numérique-coop-conseiller_numerique_id) | texte | non | Identifiant conseiller numérique transmis par la Coop |
| [`cn_pg_id`](#identifiant-officiel-du-conseiller-numérique-cn_pg_id) | entier | non | Identifiant officiel du conseiller numérique |
| [`coop_id`](#identifiant-du-compte-coop-coop_id) | UUID | non | Identifiant du compte Coop |
| [`is_coordinateur`](#coordinateur-is_coordinateur) | booléen | non | Coordinateur de conseillers numériques (copie figée) |
| [`is_mediateur`](#médiateur-is_mediateur) | booléen | non | Médiateur numérique |
| [`formation_fne_ac`](#formation-aidants-connect-formation_fne_ac) | booléen | non | Formation suivie (Aidants Connect) |
| [`profession_ac`](#profession-aidants-connect-profession_ac) | texte | non | Profession déclarée dans Aidants Connect |
| [`nb_accompagnements_ac`](#nombre-daccompagnements-aidants-connect-nb_accompagnements_ac) | entier | non | Nombre d'accompagnements Aidants Connect |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création de la ligne |
| [`updated_at`](#date-de-dernière-modification-updated_at) | horodatage | non | Date de dernière modification réelle |
| [`edited_by`](#auteur-de-la-dernière-écriture-edited_by) | texte | non | Auteur de la dernière écriture |
| [`deleted_at`](#marqueur-de-suppression-deleted_at) | horodatage | non | Marqueur de suppression logique |
| [`deleted_by`](#sources-du-marqueur-de-suppression-deleted_by) | liste de textes | non | Sources ayant posé le marqueur de suppression |
| [`is_referent_ac`](#référent-aidants-connect-is_referent_ac) | booléen | oui (défaut `false`) | Référent Aidants Connect |
| [`updated_at_ac`](#fraîcheur-aidants-connect-updated_at_ac) | horodatage | non | Fraîcheur côté Aidants Connect |
| [`is_visible`](#visibilité-publique-is_visible) | booléen | non | Choix de visibilité publique (copie figée) |
| [`updated_at_coop`](#fraîcheur-coop-updated_at_coop) | horodatage | non | Fraîcheur côté Coop (figée) |
| [`updated_at_idposte`](#fraîcheur-fichier-conum-updated_at_idposte) | horodatage | non | Fraîcheur côté fichier des postes CoNum |

### **Identifiant\*** — `id`
- Type : entier (généré automatiquement) · Remplissage : obligatoire
- Alimenté par : base de données (séquence) · Lien : —

Identifiant technique de la personne dans l'entrepôt, référencé par les affectations, postes, contrats et formations. Il est stable tant que la personne n'est pas fusionnée ; en cas de fusion, seul l'identifiant de la ligne gagnante subsiste. Il ne porte aucune signification métier et n'est pas un identifiant à communiquer à l'extérieur comme référence pérenne.
*Exemple : 12345*

### Prénom — `prenom`
- Type : texte (50 caractères max.) · Remplissage : facultatif
- Alimenté par : Aidants Connect, fichier des postes CoNum, application Coop · Lien : —

**Donnée à caractère personnel.** Prénom de la personne. Lorsqu'il est connu de plusieurs sources, Aidants Connect et la Coop peuvent le mettre à jour si leur information est plus récente ; le fichier des postes CoNum ne remplace jamais un prénom déjà renseigné.
Exposition : interne (MIN) ; **masqué** dans la vue `llm.personne` utilisée par l'agent Nao ; **publié sur `api.carto` uniquement** pour une personne exposée sur la carte (critères de [`main.personne_visibilite_carto`](main.personne_visibilite_carto.md)).
*Exemple : Camille (fictif)*

### Nom — `nom`
- Type : texte (50 caractères max.) · Remplissage : facultatif
- Alimenté par : Aidants Connect, fichier des postes CoNum, application Coop · Lien : —

**Donnée à caractère personnel.** Nom de famille de la personne. Mêmes règles de priorité et même niveau d'exposition que le prénom. Nom et prénom normalisés (sans accents, en minuscules, sans espaces superflus) servent de critère de rapprochement lors de la fusion automatique des doublons.
*Exemple : Exemple (fictif)*

### Coordonnées — `contact`
- Type : JSON · Remplissage : facultatif
- Alimenté par : fichier des postes CoNum (clé `idposte`), ancien import Coop (clé `coop`, figée) · Lien : —

**Donnée à caractère personnel.** Coordonnées de la personne, rangées **sous une clé par source** afin qu'aucune source n'efface les informations d'une autre : chaque écriture fusionne sa propre clé avec le contenu existant. Règle détaillée : [`contact-personne.md`](../regles/contact-personne.md).

Structure observée en base (clés uniquement) :

| Clé de premier niveau | Sous-clé | Type | Sens |
|---|---|---|---|
| `coop` | `email` | texte | adresse électronique du compte Coop — **copie figée depuis août 2026** |
| `coop` | `telephone` | texte | téléphone du compte Coop — **copie figée depuis août 2026** |
| `idposte` | `mail_pro` | texte | adresse électronique professionnelle issue du dossier CoNum |
| `idposte` | `mail_perso` | texte | adresse électronique personnelle issue du dossier CoNum — **jamais publiée** |
| `courriels` | `mail_pro` | texte | ancien format antérieur à V046, résiduel (cas isolé) |
| `telephone` | — | texte | ancien format antérieur à V046, résiduel (cas isolé) |

Environ 30 % des lignes ont un champ `contact` renseigné ; les aidants connus uniquement d'Aidants Connect n'en ont pas.

Exposition : interne (MIN) ; **absent** de la vue `llm.personne` ; sur la cartographie nationale, l'adresse publiée provient en priorité du compte Coop **lu en direct**, à défaut de `idposte.mail_pro`, et uniquement pour une personne exposée. L'adresse personnelle (`mail_perso`) n'est jamais publiée (V170).
*Exemple : `{"idposte": {"mail_pro": "prenom.nom@exemple.fr"}}` (fictif)*

### Identifiant Aidants Connect — `aidant_connect_id`
- Type : entier · Remplissage : facultatif · Unique
- Alimenté par : `aidants-connect-dag.py` · Lien : identifiant de l'aidant dans l'API Aidants Connect

Identifiant de l'aidant dans Aidants Connect ; c'est la clé avec laquelle l'import Aidants Connect retrouve la personne. Renseigné pour environ trois quarts des lignes. Permet de relier la personne à son historique mensuel d'accompagnements ([`main.ac_accompagnements_mensuels`](main.ac_accompagnements_mensuels.md)).
Identifiant pseudonyme : **donnée à caractère personnel indirecte**, interne ; présent dans `llm.personne`, non publié.
*Exemple : 98765 (fictif)*

### Identifiant conseiller numérique (Coop) — `conseiller_numerique_id`
- Type : texte (50 caractères max.) · Remplissage : facultatif · Unique
- Alimenté par : ancien import Coop (attribut `conseiller_numerique.id`) · Lien : identifiant du conseiller dans l'ancien système d'information CoNum, relayé par la Coop

Identifiant du conseiller numérique tel que la Coop le transmettait (format UUID stocké en texte). Il sert de troisième clé de rapprochement lorsque ni `coop_id` ni `cn_pg_id` ne permettent de retrouver la personne. Sa présence, comme celle de `cn_pg_id`, fait considérer la personne comme conseillère numérique dans la règle de visibilité de la carte.
Identifiant pseudonyme : **donnée à caractère personnel indirecte**, interne ; présent dans `llm.personne`, non publié.
*Exemple : 0f1e2d3c-4b5a-6978-8a9b-0c1d2e3f4a5b (fictif)*

### Identifiant officiel du conseiller numérique — `cn_pg_id`
- Type : entier · Remplissage : facultatif · Unique
- Alimenté par : `schema-idPoste.py` (fichier des postes CoNum) ; adopté aussi par la Coop · Lien : identifiant officiel du dispositif Conseiller numérique (ANCT)

Identifiant stable et unique du conseiller numérique dans le dispositif national ; c'est la clé avec laquelle l'import des postes CoNum retrouve la personne, et la même valeur est connue de la Coop. Les postes, contrats et subventions CoNum se rattachent à la personne par ce biais.
Identifiant pseudonyme : **donnée à caractère personnel indirecte**, interne ; présent dans `llm.personne`, non publié.
*Exemple : 4321 (fictif)*

### Identifiant du compte Coop — `coop_id`
- Type : UUID · Remplissage : facultatif · Unique
- Alimenté par : application Coop · Lien : identifiant utilisateur de la Coop de la médiation numérique

Identifiant du compte utilisateur Coop. C'est **la clé qui relie la personne au schéma `coop`** : les affectations à des lieux ([`main.personne_affectations_lieu`](main.personne_affectations_lieu.md)), les activités (`coop.activites`, via `coop.mediateurs.user_id`, voir [lecture des activités](../sources/coop.md#lire-les-activites)), la visibilité et les coordonnées publiées sur la carte passent toutes par elle. Conséquence : **une personne sans `coop_id` n'a aucun lieu d'activité et n'apparaît jamais sur la carte**, quel que soit son statut de conseiller numérique ou d'aidant.
Identifiant pseudonyme : **donnée à caractère personnel indirecte**, interne ; présent dans `llm.personne`, non publié.
*Exemple : 3fa85f64-5717-4562-b3fc-2c963f66afa6 (fictif)*

### Coordinateur — `is_coordinateur`
- Type : booléen · Remplissage : facultatif
- Alimenté par : ancien import Coop (présence d'un profil coordinateur) — **copie figée depuis août 2026** · Lien : —

Vrai si la personne avait un profil de coordinatrice ou coordinateur de conseillers numériques dans la Coop. Cette valeur n'est plus mise à jour depuis l'arrêt de l'import des personnes Coop (août 2026) : pour une information à jour, il faut consulter le schéma `coop`. Vide pour les personnes inconnues de la Coop.
*Exemple : false*

### Médiateur — `is_mediateur`
- Type : booléen · Remplissage : facultatif
- Alimenté par : fichier des postes CoNum (toujours vrai pour un conseiller numérique) ; ancien import Coop (présence d'un profil médiateur, figé depuis août 2026) · Lien : —

Vrai si la personne exerce la médiation numérique. Tout conseiller numérique est médiateur par définition ; l'ancien import Coop le posait aussi pour les comptes ayant un profil médiateur et pour tous les coordinateurs. Depuis V164, ce champ **ne conditionne plus** l'affichage sur la carte : la qualité de médiateur y est établie en direct par la présence dans le schéma `coop`. Les médiateurs inscrits sur la Coop après la mi-août 2026 peuvent donc avoir ce champ vide.
*Exemple : true*

### Formation Aidants Connect — `formation_fne_ac`
- Type : booléen · Remplissage : facultatif
- Alimenté par : `aidants-connect-dag.py` (attribut `formation_fne` de l'API) · Lien : Aidants Connect

Indicateur transmis par Aidants Connect relatif à la formation de l'aidant *(sens précis à confirmer : formation financée par le Fonds national pour l'emploi (FNE) d'après le nom de l'attribut)*. Champ propre à Aidants Connect, aucune autre source ne l'alimente.
*Exemple : true*

### Profession (Aidants Connect) — `profession_ac`
- Type : texte · Remplissage : facultatif
- Alimenté par : `aidants-connect-dag.py` (attribut `profession` de l'API) · Lien : Aidants Connect

Profession déclarée par l'aidant ou sa structure dans Aidants Connect, en **saisie libre** : les valeurs ne sont pas normalisées (variantes de casse, d'écriture inclusive, de libellé pour un même métier — assistant·e social·e, travailleur social, agent France Services, conseiller numérique…). À regrouper avant tout comptage. Dans la vue destinée à l'agent Nao, les valeurs qui ressemblent à une adresse électronique sont masquées par précaution.
*Exemple : Agent d'accueil*

### Nombre d'accompagnements (Aidants Connect) — `nb_accompagnements_ac`
- Type : entier · Remplissage : facultatif
- Alimenté par : `aidants-connect-dag.py` (attribut `get_supports_number` de l'API) · Lien : Aidants Connect

Nombre d'accompagnements réalisés par l'aidant tel que renvoyé par Aidants Connect lors du dernier import *(période couverte par ce compteur à confirmer)*. Pour un suivi dans le temps, préférer l'historique mensuel [`main.ac_accompagnements_mensuels`](main.ac_accompagnements_mensuels.md).
*Exemple : 42*

### Date de création — `created_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif · Défaut : heure courante
- Alimenté par : base de données · Lien : —

Date d'insertion de la ligne dans l'entrepôt. Ne reflète pas la date d'entrée de la personne dans un dispositif.
*Exemple : 2026-03-14 05:12:40*

### Date de dernière modification — `updated_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : base de données (déclencheur) · Lien : —

Date de la dernière modification **effective** de la ligne, toutes sources confondues : elle n'avance que si au moins une valeur a réellement changé (V059). Pour savoir quelle source a écrit en dernier, voir `edited_by` ; pour la fraîcheur d'une source donnée, voir les colonnes `updated_at_*`.
*Exemple : 2026-10-18 05:03:11*

### Auteur de la dernière écriture — `edited_by`
- Type : texte (50 caractères max.) · Remplissage : facultatif (renseigné automatiquement)
- Alimenté par : chaque écrivain, à défaut le rôle de connexion à la base (déclencheur) · Lien : —

Nom de la source ou du rôle technique ayant écrit la ligne en dernier. Les imports signent explicitement leurs écritures ; lorsqu'aucune valeur n'est fournie, la base inscrit le nom du rôle de connexion. La valeur `sonum` correspond au rôle de connexion générique de l'entrepôt *(écrivain précis — application Coop, fusions, scripts — à confirmer)*. La valeur `aidant-connect` (sans « s ») est une variante historique isolée.
Absent de la vue `llm.personne`.

Valeurs possibles : `aidants-connect` | `id-poste` | `coop` | `sonum` | `aidant-connect`
*Exemple : id-poste*

### Marqueur de suppression — `deleted_at`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : historiquement l'import Aidants Connect et l'ancien import Coop ; MIN *(écrivains actuels à confirmer, voir ci-dessous)* · Lien : —

Date à laquelle une source a marqué la personne comme supprimée. **Attention : ce n'est pas un signal de fin d'activité.** Le marqueur est posé par une source (par exemple au retrait d'une habilitation Aidants Connect, ou à la suppression d'un compte Coop) et n'est jamais effacé quand une autre source continue de faire vivre la personne : une personne marquée supprimée peut être une conseillère numérique en poste avec un compte Coop actif. Pour cette raison, la cartographie nationale ne s'en sert pas (V171) et MIN ne le filtre pas. Pour savoir si une personne est en activité, consulter ses affectations d'emploi et de lieu.
Environ un tiers des lignes portent ce marqueur. *(Les documents de référence divergent sur l'écrivain Aidants Connect actuel : la documentation de la source indique que l'import ne touche plus ce champ côté personne, alors que des marqueurs `aidants-connect` existent en base ; leurs dates s'arrêtent en février 2026.)*
*Exemple : 2026-02-09 05:00:00*

### Sources du marqueur de suppression — `deleted_by`
- Type : liste de textes · Remplissage : facultatif
- Alimenté par : mêmes écrivains que `deleted_at` · Lien : —

Liste cumulative des sources ayant marqué la personne comme supprimée ; une source s'y ajoute sans doublon, aucune ne s'en retire. Quelques lignes portent une liste sans date dans `deleted_at` (incohérence résiduelle).
Absent de la vue `llm.personne`.

Valeurs possibles (observées) : `{coop}` | `{aidants-connect}` | `{aidants-connect,coop}`
*Exemple : {coop}*

### **Référent Aidants Connect\*** — `is_referent_ac`
- Type : booléen · Remplissage : obligatoire · Défaut : `false`
- Alimenté par : `aidants-connect-dag.py` (attribut `is_manager` de l'API) · Lien : Aidants Connect

Vrai si la personne est référente de sa structure dans Aidants Connect (responsable de l'habilitation, pas nécessairement aidante active). Faux par défaut, y compris pour les personnes inconnues d'Aidants Connect (V057).
*Exemple : false*

### Fraîcheur Aidants Connect — `updated_at_ac`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : `aidants-connect-dag.py` (date de mise à jour renvoyée par l'API) · Lien : Aidants Connect

Dernière date de mise à jour de l'aidant **côté Aidants Connect**. Elle ne régresse jamais et sert de curseur à l'import incrémental (seuls les aidants modifiés depuis la plus grande valeur connue sont redemandés) ainsi que de garde : une donnée plus ancienne n'écrase pas une donnée plus récente (V058).
*Exemple : 2026-10-17 14:22:05*

### Visibilité publique — `is_visible`
- Type : booléen · Remplissage : facultatif · Défaut : vide
- Alimenté par : ancien import Coop (drapeau posé par le médiateur) — **copie figée depuis août 2026** · Lien : —

Choix exprimé par la personne d'apparaître ou non dans les services publics (cartographie nationale). `false` = la personne a demandé à être masquée ; vide ou `true` = pas d'opposition (V062). Lors d'une fusion, le refus de visibilité l'emporte.
**Ce champ n'est plus la référence** : depuis V164, la carte lit le drapeau en direct dans le compte Coop de la personne (et depuis V206, la recherche de médiateurs par nom aussi), ce qui garantit qu'un changement d'avis est pris en compte sans délai. La colonne est conservée comme copie historique ; ne pas l'utiliser pour décider d'une publication. Voir [`main.personne_visibilite_carto`](main.personne_visibilite_carto.md).
*Exemple : false*

### Fraîcheur Coop — `updated_at_coop`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : ancien import Coop (date de modification du compte) — **figé depuis août 2026** · Lien : Coop

Dernière date de modification du compte Coop telle que connue lors du dernier import des personnes Coop (V064). Les valeurs s'arrêtent début août 2026, date d'arrêt de cet import.
*Exemple : 2026-08-06 05:57:46*

### Fraîcheur fichier CoNum — `updated_at_idposte`
- Type : horodatage (sans fuseau) · Remplissage : facultatif
- Alimenté par : `schema-idPoste.py` (heure du traitement) · Lien : dispositif Conseiller numérique

Date du dernier passage de l'import des postes CoNum ayant concerné la personne (V064). Réécrite à chaque import, même sans changement de donnée.
*Exemple : 2026-10-08 08:28:37*
