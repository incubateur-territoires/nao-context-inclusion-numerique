# `main.structure_administrative` — Structure administrative (entité légale)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle

Une ligne représente une **entité légale** identifiée par un SIRET (ou, en Nouvelle-Calédonie et en Polynésie française, par un RIDET) : association, collectivité, établissement public, entreprise… C'est la structure qui **emploie** des médiatrices et médiateurs numériques, **signe** une convention, **bénéficie** d'une subvention (Conseiller numérique, France Numérique Ensemble) ou **siège** dans une gouvernance territoriale.

La table est née de la refonte 2026 de l'ancienne table `main.structure`, qui mélangeait deux notions : l'entité légale (cette table) et le lieu physique où le public est accueilli ([`main.lieu_inclusion`](main.lieu_inclusion.md)) — V068.

Elle est alimentée par l'import des postes Conseiller numérique (`schema-idPoste.py`), par l'import Aidants Connect (`aidants-connect-dag.py`), par le rattrapage SIRENE (`sirene-backfill-dag.py`) et par l'application **MIN** (Mon Inclusion Numérique : création, fusion, canonisation depuis l'interface d'administration). Elle est lue par MIN, par la Coop de la médiation numérique (rattachement des employeurs et des activités), par l'API [`api.aidants_connect`](api.aidants_connect.md) et, sans les données nominatives, par l'outil d'analyse Nao (`llm.structure_administrative`).

## Identité et clés

- Clé primaire : `id` (entier attribué automatiquement)
- Clés uniques :
  - `(siret, denomination_antenne)` — contrainte `UNIQUE NULLS NOT DISTINCT` : deux valeurs vides sont considérées comme égales (voir « Choix de conception »)
  - `ridet`
  - `structure_coop_id`, `structure_tp_id`, `structure_ac_id` (un identifiant de chaque source au plus une fois)
  - `old_main_structure_id`
- Clés étrangères :
  - `adresse_id` → `main.adresse.id`
  - `categorie_juridique` → `reference.categories_juridiques.code`
- Tables qui pointent vers celle-ci : [`main.poste`](main.poste.md), [`main.contrat`](main.contrat.md), [`main.personne_affectations_emploi`](main.personne_affectations_emploi.md), [`main.contact_structure_administrative`](main.contact_structure_administrative.md), [`main.conum_labellisation`](main.conum_labellisation.md), `min.membre`, `min.utilisateur`, `coop.employes_structures`, `coop.activites`
- Contrôles de format : `siret` = exactement 14 chiffres ; `ridet` = 7 à 10 chiffres
- Volumétrie indicative : ~11 860 lignes, dont ~11 810 non supprimées (base dev au 2026-10-22)

## Cycle de vie

- **Création** : par l'import Conseiller numérique (structures employeuses du fichier des postes, rattachées par SIRET et adresse), par l'import Aidants Connect (structures habilitées) et par MIN. Les imports Coop et cartographie ont créé des lignes pendant la transition (valeurs `coop` et `carto` de `edited_by`) mais n'écrivent plus dans cette table : la cartographie n'alimente plus que les lieux d'inclusion.
- **Mise à jour** : règle « premier arrivé conserve, on complète les trous ». Le SIRET, le RIDET et `denomination_antenne` forment la clé et ne sont jamais écrasés ; les identifiants de sources sont posés une fois ; les données SIRENE sont complétées sans jamais être remplacées par une valeur vide. Détail : [`regles-survivance.md`](../regles/regles-survivance.md#entité-structure).
- **Suppression** : logique (*soft delete*). La ligne reçoit `deleted_at` et la source à l'origine de la suppression est ajoutée à `deleted_by` ; elle reste en base.
- **Fusion de doublons** : la structure perdante **n'est pas supprimée physiquement** : elle reçoit un `deleted_at`, ses identifiants (SIRET, identifiants de sources) passent à la gagnante, et l'opération est journalisée dans `audit.structure_merge_log`, seule trace du lien entre les deux. Une structure « disparue » a donc le plus souvent été absorbée. Voir [`cycle-de-vie-structures-membres.md`](../regles/cycle-de-vie-structures-membres.md).

## Choix de conception

- **SIRET et RIDET en colonnes séparées, tous deux facultatifs** : les structures de Nouvelle-Calédonie et de Polynésie française ne sont pas inscrites au répertoire SIRENE de l'INSEE mais aux répertoires locaux (RIDET pour la Nouvelle-Calédonie, n° TAHITI pour la Polynésie *(usage exact de la colonne pour la Polynésie à confirmer)*). Aucune contrainte n'impose « SIRET ou RIDET » : certaines structures historiques de MIN (associations nationales notamment) n'ont pas d'ancrage SIRENE — V068. Au 2026-10-22, aucun RIDET n'est renseigné en base dev.
- **Canonique et antennes** : un même SIRET peut porter plusieurs lignes. `denomination_antenne` vide signifie que la ligne est l'**image fidèle de l'établissement INSEE** (qu'il s'agisse du siège ou d'un établissement secondaire) ; une valeur non vide signifie que le nom a été **surchargé** pour distinguer une antenne opérationnelle d'un réseau qui partage le SIRET de son siège (« grand réseau » : plusieurs délégations conventionnées sous un même établissement). La ligne **canonique** d'un SIRET est celle où `siret` est renseigné et `denomination_antenne` vide ; il y en a au plus une, garantie par l'unicité `(siret, denomination_antenne)` avec valeurs vides considérées comme égales — V068. Pour les structures sans SIRET, `denomination_antenne` porte leur nom et sert de discriminant.
- **Drapeaux `est_grand_reseau` et `est_hub`** : ils protègent des fusions automatiques les structures dont la multiplicité est voulue. Un *grand réseau* est un SIREN présent dans au moins trois départements, hors collectivités et État (catégorie juridique 7xxx) — V119. Un *hub* est une tête de réseau régionale de la médiation numérique ou un porteur de consortium, désigné par un référentiel métier — V120. Les deux notions sont distinctes : un grand réseau a plusieurs implantations, un hub a une seule implantation mais une gouvernance qui couvre plusieurs départements (ticket #1681). Ces drapeaux ne désignent pas un groupement : le rattachement se lit dans [`main.groupement_structure`](main.groupement_structure.md) ([DS-ADR-005](../../adr/005-groupement-objet-de-l-entrepot.md)), et ils seront supprimés à terme.
- **Enrichissement SIRENE autoritaire** : `denomination_sirene`, `etat_administratif`, `code_activite_principale` (NAF/APE) et `categorie_juridique` proviennent de l'API Sirene de l'INSEE, mise en cache et rafraîchie environ tous les quatre mois. Les libellés se lisent dans les référentiels [`reference.naf`](README.md#4-annexe-référentiels-et-données-territoriales) et [`reference.categories_juridiques`](README.md#4-annexe-référentiels-et-données-territoriales). Voir [`enrichissement-sirene-ban.md`](../sources/enrichissement-sirene-ban.md).
- **Distinction avec le lieu d'inclusion** : l'entité légale porte les données régaliennes (postes, contrats, subventions, conventions, gouvernance) ; l'accueil du public, les horaires et les services relèvent de [`main.lieu_inclusion`](main.lieu_inclusion.md). Le lien direct entre les deux tables a été supprimé faute de qualité suffisante (V123) ; le lieu porte son propre SIRET, sans clé étrangère vers cette table.
- **Coordonnées héritées en JSON** : le champ `contact` reprend l'ancien format de `main.structure`. Sa dépréciation au profit de [`main.contact`](main.contact.md) et [`main.contact_structure_administrative`](main.contact_structure_administrative.md) (V047) n'est pas achevée.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-id) | entier | auto | Identifiant interne |
| [`old_main_structure_id`](#ancien-identifiant-mainstructure-old_main_structure_id) | entier | non | Identifiant dans l'ancienne table `main.structure` |
| [`siret`](#siret-siret) | texte (14) | non | SIRET de l'établissement |
| [`ridet`](#ridet-ridet) | texte (10) | non | RIDET (Nouvelle-Calédonie, Polynésie) |
| [`denomination_sirene`](#dénomination-sirene-denomination_sirene) | texte | non | Raison sociale selon SIRENE |
| [`rna`](#numéro-rna-rna) | texte (10) | non | Numéro RNA d'association |
| [`denomination_antenne`](#dénomination-de-lantenne-denomination_antenne) | texte (255) | non | Nom surchargé de l'antenne |
| [`adresse_id`](#adresse-adresse_id) | entier | non | Adresse de la structure |
| [`structure_coop_id`](#identifiant-coop-structure_coop_id) | UUID | non | Identifiant Coop |
| [`structure_tp_id`](#identifiant-tableau-de-pilotage-structure_tp_id) | entier | non | Identifiant tableau de pilotage Conseiller numérique |
| [`structure_ac_id`](#identifiant-aidants-connect-structure_ac_id) | UUID | non | Identifiant Aidants Connect |
| [`etat_administratif`](#état-administratif-etat_administratif) | texte | non | État SIRENE (actif / fermé / cessé) |
| [`code_activite_principale`](#code-dactivité-principale-nafape-code_activite_principale) | texte (6) | non | Code NAF/APE |
| [`categorie_juridique`](#catégorie-juridique-categorie_juridique) | texte (4) | non | Catégorie juridique INSEE |
| [`publique`](#structure-publique-publique) | booléen | non | Structure publique ou privée |
| [`nb_mandats_ac`](#nombre-de-mandats-aidants-connect-nb_mandats_ac) | entier | non | Nombre de mandats Aidants Connect |
| [`contact`](#coordonnées-héritées-contact) | JSON | non | Coordonnées héritées (déprécié) |
| [`deleted_at`](#date-de-suppression-deleted_at) | horodatage | non | Date de suppression logique |
| [`deleted_by`](#supprimée-par-deleted_by) | liste de textes | non | Sources ayant supprimé |
| [`edited_by`](#dernier-écrivain-edited_by) | texte (50) | non | Dernier écrivain |
| [`last_sirene_enrich_at`](#dernier-enrichissement-sirene-last_sirene_enrich_at) | date | non | Date du dernier enrichissement SIRENE |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création |
| [`updated_at`](#date-de-modification-updated_at) | horodatage | non | Date de dernière modification |
| [`updated_at_coop`](#modification-par-la-coop-updated_at_coop) | horodatage | non | Dernière modification par la Coop |
| [`updated_at_idposte`](#modification-par-limport-conseiller-numérique-updated_at_idposte) | horodatage | non | Dernière modification par l'import Conseiller numérique |
| [`updated_at_ac`](#modification-par-aidants-connect-updated_at_ac) | horodatage | non | Dernière modification par Aidants Connect |
| [`est_grand_reseau`](#appartient-à-un-grand-réseau-est_grand_reseau) | booléen | non (défaut `false`) | Appartient à un grand réseau |
| [`est_hub`](#tête-de-réseau-régionale-hub-est_hub) | booléen | non (défaut `false`) | Tête de réseau régionale (hub) |

### **Identifiant** — `id`
- Type : entier · Remplissage : attribué automatiquement par la base
- Alimenté par : séquence interne

Identifiant technique stable de la structure, utilisé par toutes les tables qui s'y rattachent (postes, contrats, membres de gouvernance, utilisateurs MIN…). Attention : les identifiants de structures et ceux de `main.lieu_inclusion` sont tirés de séquences distinctes ; un même nombre peut désigner une structure **et** un lieu sans rapport entre eux. Précisez toujours la table d'origine d'un identifiant.

*Exemple : 4821*

### **Ancien identifiant `main.structure`** — `old_main_structure_id`
- Type : entier · Remplissage : facultatif
- Alimenté par : migration de la refonte (V073)

Colonne d'audit de la transition : identifiant de la ligne de l'ancienne table `main.structure` qui a donné naissance à cette structure lors du regroupement par SIRET. Pour retrouver toutes les anciennes lignes absorbées, joindre par SIRET. Vide pour les structures créées après la refonte. Colonne destinée à être supprimée à la fin de la refonte.

*Exemple : 12034*

### **SIRET** — `siret`
- Type : texte (14 chiffres exactement) · Remplissage : facultatif
- Alimenté par : sources (Conseiller numérique, Aidants Connect, MIN) · Lien : répertoire SIRENE (INSEE)

Numéro SIRET de l'établissement (SIREN à 9 chiffres + NIC à 5 chiffres). Il forme avec `denomination_antenne` la clé d'unicité de la table et n'est jamais écrasé par un import. Vide pour les structures sans ancrage SIRENE (associations nationales historiques de MIN, structures d'outre-mer identifiées par un RIDET). Un même SIRET peut figurer sur plusieurs lignes (canonique + antennes) ; il peut aussi avoir été transféré sur une autre ligne lors d'une fusion. Les neuf premiers chiffres (SIREN) servent au calcul des drapeaux `est_grand_reseau` et `est_hub`.

*Exemple : 12345678900012*

### **RIDET** — `ridet`
- Type : texte (7 à 10 chiffres) · Remplissage : facultatif
- Alimenté par : *(aucune source ne le renseigne à ce jour en base dev)* · Lien : répertoire RIDET (ISEE Nouvelle-Calédonie)

Identifiant d'entreprise et d'établissement de Nouvelle-Calédonie (et, selon le commentaire de la base, de Polynésie française), territoires où le SIRET ne s'applique pas. Unique dans la table.

*Exemple : 1234567*

### **Dénomination SIRENE** — `denomination_sirene`
- Type : texte · Remplissage : facultatif
- Alimenté par : enrichissement SIRENE (`schema-idPoste.py`, `aidants-connect-dag.py`, `sirene-backfill-dag.py`) · Lien : API Sirene (INSEE)

Raison sociale officielle de l'unité légale ou enseigne de l'établissement, telle que renvoyée par l'INSEE. C'est le nom de référence de la structure depuis la refonte (l'ancienne colonne `nom` a disparu). Complétée mais jamais remplacée par une valeur vide.

*Exemple : ASSOCIATION NUMERIQUE POUR TOUS*

### **Numéro RNA** — `rna`
- Type : texte (10) · Remplissage : facultatif
- Alimenté par : *(aucune source ne le renseigne à ce jour en base dev)* · Lien : Répertoire national des associations

Identifiant d'association au Répertoire national des associations (format W + 9 chiffres). Prévu par le modèle, vide en base dev au 2026-10-22.

*Exemple : W123456789*

### **Dénomination de l'antenne** — `denomination_antenne`
- Type : texte (255) · Remplissage : facultatif
- Alimenté par : sources ou MIN lors de la création · Lien : —

Second élément de la clé d'unicité. **Vide** : la ligne est l'image fidèle de l'établissement INSEE (siège ou établissement secondaire) ; c'est la ligne **canonique** du SIRET. **Renseignée** : le nom a été surchargé pour distinguer une antenne opérationnelle (délégation locale d'un réseau national qui partage le SIRET de son siège) ou, en l'absence de SIRET, pour nommer une structure non immatriculée. Jamais écrasée par un import.

Ne pas en déduire « vide = siège » : un établissement secondaire immatriculé à son propre SIRET a aussi une dénomination d'antenne vide.

*Exemple : Réseau Exemple — délégation de Ville-Exemple*

### **Adresse** — `adresse_id`
- Type : entier · Remplissage : facultatif
- Alimenté par : géocodage BAN de l'adresse fournie par la source · Lien : `main.adresse.id`, Base Adresse Nationale

Adresse de la structure (en principe le siège ou l'établissement SIRENE). L'import Conseiller numérique la remplace lorsqu'il géocode sa propre adresse. Renseignée sur la quasi-totalité des lignes.

*Exemple : 30517*

### **Identifiant Coop** — `structure_coop_id`
- Type : identifiant UUID · Remplissage : facultatif
- Alimenté par : historique de l'import Coop ; écritures MIN · Lien : Coop de la médiation numérique

Identifiant de la structure employeuse dans la Coop de la médiation numérique. Unique dans la table, posé une fois et jamais écrasé.

*Exemple : 3f2b8c1e-7a4d-4e9b-9c11-2d5e6f708192*

### **Identifiant tableau de pilotage** — `structure_tp_id`
- Type : entier · Remplissage : facultatif
- Alimenté par : `schema-idPoste.py` · Lien : fichier des postes Conseiller numérique

Identifiant de la structure dans le tableau de pilotage du dispositif Conseiller numérique (« id structure » des exports). Unique : lorsque plusieurs lignes partagent un SIRET et une adresse, l'import le rattache à l'antenne dont le nom ressemble le plus, à défaut à la ligne canonique (voir [`id-poste-regles.md`](../regles/id-poste-regles.md)).

*Exemple : 5528*

### **Identifiant Aidants Connect** — `structure_ac_id`
- Type : identifiant UUID · Remplissage : facultatif
- Alimenté par : `aidants-connect-dag.py` · Lien : API Aidants Connect

Identifiant de l'organisation habilitée dans Aidants Connect. Unique dans la table.

*Exemple : a1b2c3d4-0000-4000-8000-123456789abc*

### **État administratif** — `etat_administratif`
- Type : texte · Remplissage : facultatif
- Alimenté par : enrichissement SIRENE · Lien : API Sirene (INSEE)

Situation de l'établissement et de son unité légale au répertoire SIRENE. Complété, jamais remplacé par une valeur vide. Quelques lignes anciennes, créées par l'import Coop, portent encore le code court INSEE (`A` = actif, `F` = fermé) au lieu du libellé.

Valeurs possibles : `Entreprise active / Etablissement actif` | `Entreprise active / Etablissement fermé` | `Entreprise cessée` | `A` | `F`
*Exemple : Entreprise active / Etablissement actif*

### **Code d'activité principale (NAF/APE)** — `code_activite_principale`
- Type : texte (6) · Remplissage : facultatif
- Alimenté par : enrichissement SIRENE · Lien : nomenclature NAF rév. 2, [`reference.naf`](README.md#4-annexe-référentiels-et-données-territoriales) (colonne `code`)

Code d'activité principale de l'établissement, au format de la nomenclature d'activités française (deux chiffres, point, deux chiffres, lettre). Aucune clé étrangère, mais la quasi-totalité des valeurs se retrouve dans `reference.naf`. Les plus fréquents relèvent de l'administration publique (84), de l'action sociale (88) et des associations (94).

*Exemple : 94.99Z*

### **Catégorie juridique** — `categorie_juridique`
- Type : texte (4) · Remplissage : facultatif · Défaut : vide
- Alimenté par : enrichissement SIRENE · Lien : [`reference.categories_juridiques`](README.md#4-annexe-référentiels-et-données-territoriales) (clé étrangère sur `code`)

Code de catégorie juridique INSEE à 4 chiffres. Le premier chiffre donne la famille (7 = personne morale de droit public, notamment les collectivités ; 9 = groupement de droit privé, notamment les associations). Sert à exclure les collectivités du calcul de `est_grand_reseau`.

*Exemple : 9220 (association déclarée)*

### **Structure publique** — `publique`
- Type : booléen · Remplissage : facultatif
- Alimenté par : `schema-idPoste.py` (colonne « publique/privée » du fichier des postes) · Lien : —

Vrai si la structure est déclarée publique dans le dispositif Conseiller numérique, faux si elle est déclarée privée. Vide pour les structures qui ne viennent pas de cette source (environ deux tiers des lignes). Ce n'est pas un calcul à partir de la catégorie juridique.

*Exemple : true*

### **Nombre de mandats Aidants Connect** — `nb_mandats_ac`
- Type : entier · Remplissage : facultatif
- Alimenté par : `aidants-connect-dag.py` · Lien : API Aidants Connect

Nombre de mandats Aidants Connect rattachés à l'organisation habilitée, tel que fourni par l'API *(périmètre exact — mandats actifs ou cumulés — à confirmer)*. Renseigné uniquement pour les structures Aidants Connect ; complété sans être remplacé par une valeur vide.

*Exemple : 42*

### **Coordonnées héritées** — `contact`
- Type : JSON · Remplissage : facultatif
- Alimenté par : `schema-idPoste.py` ; historique des imports Coop et cartographie · Lien : —

Bloc de coordonnées hérité de l'ancienne table `main.structure`, **déprécié** au profit de [`main.contact`](main.contact.md) (V047). Il mélange deux natures de données :

- des **coordonnées d'organisation**, publiques : `site_web`, `telephone` (standard de la structure) et `courriels.email` (adresse générique), issues des imports Coop et cartographie ;
- des **données à caractère personnel** du référent Conseiller numérique : `nom`, `prenom`, `telephone` et les adresses de `courriels.mail_gestionnaire`, `courriels.mail_2`, `courriels.referent_hierarchique`, issues du fichier des postes. Elles ne sont jamais exposées publiquement ; la vue destinée à l'outil d'analyse Nao ne conserve que `site_web` et `telephone`.

Clés observées en base (base dev, ~4 300 lignes renseignées, dont ~540 objets vides) :

| Clé | Type | Contenu | Nature |
|---|---|---|---|
| `nom` | texte | Nom du référent | donnée personnelle |
| `prenom` | texte | Prénom du référent | donnée personnelle |
| `telephone` | texte | Numéro de téléphone (référent ou standard selon la source) | donnée personnelle ou d'organisation *(selon l'origine de la ligne)* |
| `site_web` | texte | Site internet de la structure | organisation |
| `courriels` | objet | Adresses électroniques, une clé par rôle (voir ci-dessous) | mixte |
| `courriels.mail_gestionnaire` | texte | Adresse du gestionnaire de la structure (fichier des postes) | donnée personnelle |
| `courriels.mail_2` | texte | Adresse secondaire (fichier des postes) | donnée personnelle |
| `courriels.referent_hierarchique` | texte | Adresse du référent hiérarchique (fichier des postes) | donnée personnelle |
| `courriels.email` | texte | Adresse de contact générique (Coop, cartographie) | organisation |
| `courriels.email_0` | texte | Variante rare d'adresse générique *(origine à confirmer)* | *(à confirmer)* |

*Exemple (fictif, coordonnées d'organisation) : `{"site_web": "https://www.exemple.fr", "telephone": "+33100000000", "courriels": {"email": "contact@exemple.fr"}}`*

### **Date de suppression** — `deleted_at`
- Type : horodatage · Remplissage : facultatif
- Alimenté par : sources, fusion de doublons, MIN · Lien : —

Date de la suppression logique. Vide = structure en vigueur. Toute requête métier doit filtrer `deleted_at IS NULL`. Une structure supprimée a souvent été fusionnée dans une autre (voir « Cycle de vie »).

*Exemple : 2026-07-27 09:04:36*

### **Supprimée par** — `deleted_by`
- Type : liste de textes · Remplissage : facultatif
- Alimenté par : sources, MIN · Lien : —

Liste cumulative des auteurs de la suppression : nom de source (`aidants-connect`) ou identifiant d'utilisateur MIN (UUID ou entier). Une source ne s'y inscrit qu'une fois.

*Exemple : {aidants-connect}*

### **Dernier écrivain** — `edited_by`
- Type : texte (50) · Remplissage : facultatif
- Alimenté par : chaque écriture · Lien : —

Marqueur de la source ayant écrit en dernier la ligne. Les valeurs observées mêlent des noms de sources, des noms de comptes de base de données (repris tels quels de l'ancienne table `main.structure`, qui les posait automatiquement) et des noms de scripts de reprise ponctuels.

Valeurs possibles : `aidants-connect` | `id-poste` | `carto` | `coop` | `min` | `min_scalingo` | `app_python` | `sonum` | `migrate_ac_addresses.py` | `update_conum_siret_divergences.py` | vide
*Exemple : id-poste*

### **Dernier enrichissement SIRENE** — `last_sirene_enrich_at`
- Type : date · Remplissage : facultatif
- Alimenté par : `sirene-backfill-dag.py`, `aidants-connect-dag.py` · Lien : API Sirene (INSEE)

Date à laquelle la structure a été interrogée pour la dernière fois auprès de l'INSEE. Sert à sélectionner les structures à rafraîchir (enrichissement manquant ou plus ancien que le délai de fraîcheur). La date est posée même si le SIRET est introuvable, pour ne pas bloquer la file. Quelques lignes portent la date conventionnelle `1900-01-01` *(signification exacte à confirmer : vraisemblablement un marqueur « à ré-enrichir en priorité »)*.

*Exemple : 2026-10-19*

### **Date de création** — `created_at`
- Type : horodatage · Remplissage : facultatif · Défaut : date et heure d'insertion
- Alimenté par : base de données · Lien : —

Date d'insertion de la ligne dans la table. Les lignes issues de la refonte portent la date de leur reprise (été 2025 au plus tôt), pas la date de création historique de la structure.

*Exemple : 2026-05-22 10:15:00*

### **Date de modification** — `updated_at`
- Type : horodatage · Remplissage : facultatif
- Alimenté par : déclencheur automatique à chaque mise à jour · Lien : —

Date de la dernière modification de la ligne, toutes sources confondues.

*Exemple : 2026-10-19 12:35:15*

### **Modification par la Coop** — `updated_at_coop`
- Type : horodatage · Remplissage : facultatif
- Alimenté par : historique de l'import Coop · Lien : —

Date de la dernière modification issue de la Coop. Plus alimentée depuis l'arrêt de l'import Coop (copie figée).

*Exemple : 2026-08-10 08:00:00*

### **Modification par l'import Conseiller numérique** — `updated_at_idposte`
- Type : horodatage · Remplissage : facultatif
- Alimenté par : prévu pour `schema-idPoste.py` · Lien : —

Date de la dernière modification issue du fichier des postes Conseiller numérique. Prévue par le modèle, mais vide en base dev au 2026-10-22 : l'import ne la renseigne pas.

*Exemple : 2026-10-01 06:00:00*

### **Modification par Aidants Connect** — `updated_at_ac`
- Type : horodatage · Remplissage : facultatif
- Alimenté par : `aidants-connect-dag.py` · Lien : —

Date de la dernière modification issue d'Aidants Connect. Renseignée sur une petite partie des structures Aidants Connect.

*Exemple : 2026-09-30 04:00:00*

### **Appartient à un grand réseau** — `est_grand_reseau`
- Type : booléen · Remplissage : facultatif · Défaut : `false`
- Alimenté par : script de recalcul `scripts/flagger_grands_reseaux.sql`, exécuté ponctuellement · Lien : SIREN (INSEE)

Vrai si le SIREN de la structure est porté par des structures non supprimées situées dans **au moins trois départements**, et que sa catégorie juridique n'est pas celle d'une collectivité ou de l'État (7xxx). Les structures concernées (délégations territoriales d'un réseau national) ne doivent pas être fusionnées entre elles. Recalcul complet à chaque exécution (passage à vrai et retour à faux). ~940 lignes concernées en base dev (V119).

*Exemple : true*

### **Tête de réseau régionale (hub)** — `est_hub`
- Type : booléen · Remplissage : facultatif · Défaut : `false`
- Alimenté par : script `scripts/flagger_hubs.sql` à partir du référentiel métier des hubs · Lien : SIREN (INSEE)

Vrai si le SIREN de la structure figure dans le référentiel des **hubs** régionaux de la médiation numérique (structure hub ou porteur de consortium). Tous les établissements du SIREN sont marqués. Ces structures sont exclues des fusions automatiques. Distinct de `est_grand_reseau` : un hub a une seule implantation mais une gouvernance qui couvre plusieurs départements. ~30 lignes concernées en base dev (V120).

*Exemple : false*
