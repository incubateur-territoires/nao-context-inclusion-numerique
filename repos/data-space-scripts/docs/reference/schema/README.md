# Modèle de données de l'entrepôt de l'inclusion numérique

> **Statut** : vivant · **Public** : métier et tech · **Mis à jour** : 2026-10-22 · **Tickets** : — · **Base de référence** : migration Flyway V185

L'entrepôt « Data Space – Société Numérique » rassemble en un seul endroit les informations sur l'offre d'accompagnement au numérique en France : les lieux où le public est accueilli, les structures qui les font vivre, les personnes qui accompagnent (médiateurs, conseillers numériques, aidants Aidants Connect) et les moyens du dispositif Conseiller numérique (postes, contrats, formations, subventions).

Cette page s'adresse en priorité aux partenaires métier : elle décrit, en langage courant et sans prérequis technique, ce que représente chaque objet et comment les objets sont reliés entre eux. Le pourquoi de l'entrepôt, ses sources, son organisation, sa gouvernance et les conditions d'accès aux données sont présentés sur la page [Contexte, sources et gouvernance de l'entrepôt](contexte.md).

**Sommaire**

1. [Le modèle de données en texte](#1-le-modèle-de-données-en-texte)
2. [Qui est relié à quoi](#2-qui-est-relié-à-quoi)
3. [Index des fiches](#3-index-des-fiches)
4. [Annexe : référentiels et données territoriales](#4-annexe-référentiels-et-données-territoriales)
5. [Vue technique des relations (pour les intégrateurs)](#5-vue-technique-des-relations-pour-les-intégrateurs)

---

## 1. Le modèle de données en texte

Chaque objet est décrit par ce que représente une ligne, l'origine de l'information et ses liens avec les autres objets. Le nom technique de l'objet est indiqué entre parenthèses, avec un lien vers sa fiche détaillée.

### Lieux d'accueil

**Le lieu d'inclusion numérique** (table `main.lieu_inclusion`, [fiche](main.lieu_inclusion.md)). Un lieu d'inclusion numérique est un endroit physique où le public peut être accueilli et accompagné dans ses usages numériques : médiathèque, espace France Services, espace public numérique, centre social, permanence d'une association… L'ensemble des lieux forme le registre des lieux, pièce centrale du modèle, qui attribue à chaque lieu un identifiant public stable. Les lieux proviennent de trois origines : le fichier national de la cartographie de la médiation numérique (importé chaque nuit), l'application Coop de la médiation numérique (qui y écrit ses lieux en temps réel) et l'application Mon Inclusion Numérique, où les gestionnaires corrigent, masquent ou suppriment des lieux.

- Chaque lieu a au plus une adresse ; l'adresse est facultative.
- Un lieu porte, s'il en a, son identifiant dans la cartographie nationale et son identifiant dans la Coop ; chacun de ces identifiants ne désigne qu'un seul lieu.
- Un lieu n'est pas relié directement à une structure administrative : ce lien a été volontairement supprimé (voir les [choix de conception](contexte.md#5-les-grands-choix-de-conception), choix n° 1).
- Plusieurs médiateurs peuvent exercer dans un même lieu, et un médiateur peut exercer dans plusieurs lieux (voir « La présence d'un médiateur dans un lieu » plus bas).
- Un lieu peut accueillir de nombreuses activités d'accompagnement déclarées dans la Coop.

**L'adresse** (table `main.adresse`, [fiche](main.adresse.md)). Une adresse est une adresse postale normalisée selon la Base Adresse Nationale, avec sa position géographique. Elle est créée par les flux qui créent des lieux ou des structures, après vérification auprès du service national de géocodage.

- Une même adresse peut être partagée par plusieurs lieux et par plusieurs structures administratives.
- Une adresse n'est enregistrée qu'une seule fois : son identifiant dans la Base Adresse Nationale est unique.

**Le rapprochement entre un lieu de la cartographie et un lieu du registre** (table `main.lieu_appariement`, [fiche](main.lieu_appariement.md)). Une ligne affirme ou propose qu'une fiche du fichier national de la cartographie décrit tel lieu du registre géré par la Coop. C'est la mémoire durable de ces rapprochements : le fichier national est rechargé chaque nuit, alors qu'un rapprochement établi ou une décision humaine doit être conservé. Les rapprochements sont calculés chaque jour par l'entrepôt ; les propositions sont validées ou rejetées par des administrateurs dans Mon Inclusion Numérique.

- Chaque rapprochement concerne un seul lieu du registre.
- Un lieu peut faire l'objet de plusieurs rapprochements.
- Le lien avec le lieu repose sur son identifiant, sans contrôle automatique en base ; les rapprochements dont le lieu n'existe plus sont retirés chaque jour.

**L'écart entre le registre et la Coop** (vue `main.lieu_divergences_coop`, [fiche](main.lieu_divergences_coop.md)). Une ligne signale qu'une information d'un lieu (par exemple ses coordonnées) diffère entre le registre de l'entrepôt et la fiche que l'application Coop conserve pour ce même lieu. Un tel écart n'est pas une anomalie : il s'agit en général d'une correction faite dans le registre, par exemple par un gestionnaire dans Mon Inclusion Numérique, que la Coop n'a pas encore reprise. L'information est calculée à chaque consultation.

- Chaque écart concerne un seul lieu et une seule information de ce lieu.
- Un lieu peut présenter plusieurs écarts, un par information divergente.

### Structures et organisations

**La structure administrative** (table `main.structure_administrative`, [fiche](main.structure_administrative.md)). Une structure administrative est une entité légale identifiée par un numéro SIRET (ou un RIDET en Nouvelle-Calédonie et en Polynésie française) : association, collectivité, établissement public, entreprise… C'est elle qui emploie des médiateurs et des conseillers numériques, signe des conventions, reçoit des subventions ou siège dans une gouvernance territoriale. Les structures proviennent de l'import des postes de conseillers numériques, de l'import Aidants Connect, du répertoire SIRENE de l'INSEE (identité légale) et de l'application Mon Inclusion Numérique (création, fusion de doublons).

- Chaque structure a au plus une adresse ; l'adresse est facultative.
- Chaque structure peut être rattachée à une catégorie juridique de la nomenclature de l'INSEE (voir l'[annexe](#4-annexe-référentiels-et-données-territoriales)).
- Une structure est unique pour un couple « SIRET, nom d'antenne » : un même SIRET peut porter plusieurs fiches lorsqu'il s'agit d'antennes distinctes d'un même établissement.
- Une structure peut employer plusieurs personnes, porter plusieurs postes de conseiller numérique, signer plusieurs contrats, avoir plusieurs contacts et déposer plusieurs attestations de labellisation.

**Le contact de structure** (table `main.contact`, [fiche](main.contact.md)). Un contact est une personne à joindre au sein d'une structure administrative : référent du dispositif Conseiller numérique, élu ou dirigeant, référent de gouvernance, interlocuteur en préfecture… Il s'agit de données personnelles, réservées à la gestion du programme et jamais publiées. Les contacts proviennent de l'import des postes de conseillers numériques et de l'application Mon Inclusion Numérique.

- Une structure peut avoir plusieurs contacts, et un même contact peut être l'interlocuteur de plusieurs structures.
- Ce lien est enregistré dans une table de rattachement dédiée (table `main.contact_structure_administrative`, [fiche](main.contact_structure_administrative.md)) ; un contact n'est rattaché qu'une seule fois à une même structure.

**Le groupement** (table `main.groupement`, [fiche](main.groupement.md)). Un groupement est soit un hub, qui couvre un territoire, soit un grand réseau, qui rassemble des structures. Exemples : le Hub Bretagne, La Poste.

- Un hub couvre une région, ou un ou plusieurs départements. Deux hubs peuvent couvrir le même département.
- Un grand réseau rassemble plusieurs structures. Une structure appartient à un grand réseau au plus.
- Un utilisateur de Mon Inclusion Numérique peut être rattaché à un groupement.

### Personnes : médiateurs, conseillers numériques, aidants

**La personne** (table `main.personne`, [fiche](main.personne.md)). Une personne est un professionnel qui exerce une activité d'inclusion numérique : médiatrice ou médiateur inscrit à la Coop de la médiation numérique, conseillère ou conseiller numérique, aidante ou aidant habilité Aidants Connect. Une même personne connue de plusieurs dispositifs n'apparaît qu'une seule fois. Les personnes proviennent de l'import Aidants Connect, de l'import des postes de conseillers numériques et de l'application Coop. Il s'agit de données personnelles, jamais publiées telles quelles.

- Une personne porte, s'il en a, un identifiant par dispositif (Coop, Conseiller numérique, Aidants Connect) ; chacun de ces identifiants ne désigne qu'une seule personne.
- Une personne peut être employée par une ou plusieurs structures administratives, ou par aucune.
- Une personne peut exercer dans un ou plusieurs lieux, ou dans aucun.
- Une personne peut occuper des postes de conseiller numérique, avoir des contrats de travail et suivre une formation (voir la partie « Dispositif Conseiller numérique »).

**La relation d'emploi** (table `main.personne_affectations_emploi`, [fiche](main.personne_affectations_emploi.md)). Une ligne exprime qu'une personne est, ou a été, employée par une structure administrative, selon une source donnée. Exemple : une conseillère numérique salariée d'une commune, un aidant habilité au titre d'un centre communal d'action sociale. Ces relations sont déclarées par l'import des postes de conseillers numériques, par l'import Aidants Connect et par l'application Coop. Un emploi terminé n'est pas effacé : il est marqué inactif.

- Chaque relation d'emploi relie une seule personne à une seule structure administrative.
- Une personne peut avoir plusieurs employeurs, et une structure peut employer plusieurs personnes.
- Si deux sources déclarent le même emploi, il existe deux lignes, une par source.

**La présence d'un médiateur dans un lieu** (vue `main.personne_affectations_lieu`, [fiche](main.personne_affectations_lieu.md)). Une ligne indique qu'une personne exerce, ou a exercé, une activité de médiation dans un lieu d'inclusion numérique. Exemple : une médiatrice qui tient des permanences dans une médiathèque et dans un espace France Services a deux lignes. Ces informations sont lues en temps réel dans la Coop, où les médiateurs déclarent leurs lieux d'activité.

- Chaque présence relie une seule personne à un seul lieu.
- Plusieurs médiateurs peuvent exercer dans un même lieu, et un médiateur peut exercer dans plusieurs lieux.
- Cette relation (« qui intervient dans quel lieu ? ») est distincte de la relation d'emploi (« qui travaille pour quel employeur ? »).

**La visibilité d'un médiateur sur la cartographie** (vue `main.personne_visibilite_carto`, [fiche](main.personne_visibilite_carto.md)). Pour chaque présence d'une personne dans un lieu, une ligne indique si cette personne peut être affichée comme médiatrice ou médiateur de ce lieu sur la cartographie nationale, critère par critère (compte actif, choix d'être visible exprimé dans la Coop, situation d'emploi…), avec le motif d'un éventuel refus. Elle est calculée à chaque consultation.

- Chaque ligne concerne une seule personne dans un seul lieu ; il y a une ligne par présence.
- Seules les lignes où la personne est jugée visible alimentent la liste des médiateurs publiée avec chaque lieu.

**L'activité d'accompagnement** (table `coop.activites`, propre à la Coop, [lecture](../sources/coop.md#lire-les-activites)). Une activité est un accompagnement individuel ou un atelier collectif déclaré par un médiateur dans la Coop : date, durée, thématiques, nombre de bénéficiaires (en comptages anonymes). L'entrepôt n'en garde pas de copie : les applications la lisent directement dans la Coop pour les indicateurs d'activité de la médiation numérique.

- Chaque activité est déclarée par un médiateur ; le lien avec la fiche personne de l'entrepôt est facultatif (il manque lorsque le médiateur n'y est pas encore connu).
- Chaque activité se déroule dans au plus un lieu du registre ; le lieu est absent pour les activités à distance, à domicile ou dans un autre lieu.
- Un lieu comme un médiateur peuvent compter de nombreuses activités.

### Dispositif Conseiller numérique : postes, contrats, formations, subventions

Toutes les informations de cette partie, sauf l'attestation de labellisation, proviennent du tableau de pilotage national du dispositif Conseiller numérique, importé toutes les deux semaines.

**Le poste de conseiller numérique** (table `main.poste`, [fiche](main.poste.md)). Un poste est une place financée par l'État dans le cadre du dispositif Conseiller numérique, désignée par un identifiant national (l'« idPoste »), portée par une structure employeuse et, le cas échéant, occupée par un conseiller numérique. Une ligne correspond à l'occupation d'un poste par un conseiller : un même poste peut donc apparaître sur plusieurs lignes, une par conseiller successif.

- Chaque ligne de poste est rattachée à au plus une structure employeuse.
- Chaque ligne de poste est occupée par au plus un conseiller numérique ; un poste vacant n'a pas de titulaire.
- Une structure peut porter plusieurs postes, et une personne peut avoir occupé plusieurs postes.
- Un poste peut être financé par une ou plusieurs subventions.

**Le contrat de travail** (table `main.contrat`, [fiche](main.contrat.md)). Un contrat est le contrat de travail qui lie un conseiller numérique à sa structure employeuse : type de contrat, date de début, fin prévue et, le cas échéant, date de rupture. C'est l'information de référence pour savoir si un conseiller est en activité dans une structure.

- Chaque contrat concerne un seul conseiller numérique (obligatoire).
- Chaque contrat est signé avec une seule structure employeuse (renseignée en pratique).
- Un conseiller peut avoir eu plusieurs contrats, et une structure peut avoir signé plusieurs contrats.

**La formation** (table `main.formation`, [fiche](main.formation.md)). Une formation décrit le parcours de formation initiale suivi par un conseiller numérique : certification visée, durée du parcours, lieu, dates et statut de sortie. Il s'agit de données personnelles, dont seules des statistiques agrégées sont diffusées.

- Chaque formation concerne un seul conseiller numérique (obligatoire).
- En pratique, chaque conseiller a une seule formation.

**La subvention** (table `main.subvention`, [fiche](main.subvention.md)). Une subvention regroupe, pour un poste de conseiller numérique, l'ensemble des financements de l'État qui s'y rattachent : conventions, périodes, montants conventionnés, bonifications et versements, pour chacune des enveloppes du dispositif (lancement et renouvellement).

- Chaque subvention est rattachée à un seul poste (obligatoire).
- En pratique, il y a une subvention par poste.

**L'attestation de labellisation** (table `main.conum_labellisation`, [fiche](main.conum_labellisation.md)). Une attestation est une déclaration sur l'honneur déposée dans l'application Mon Inclusion Numérique, au nom d'une structure administrative, à la fin du parcours de labellisation Conseiller numérique.

- Chaque attestation concerne une seule structure administrative.
- Chaque attestation est déposée par un seul utilisateur de Mon Inclusion Numérique.
- Une structure peut avoir plusieurs attestations successives.

### Aidants Connect

Les aidants habilités Aidants Connect sont des personnes comme les autres dans l'entrepôt (voir « La personne ») : ils portent un identifiant Aidants Connect, et leurs structures d'habilitation sont enregistrées comme relations d'emploi avec des structures administratives. Ces informations proviennent de l'API publique du dispositif, importée chaque jour.

**Les accompagnements mensuels d'un aidant** (table `main.ac_accompagnements_mensuels`, [fiche](main.ac_accompagnements_mensuels.md)). Une ligne donne le nombre d'accompagnements réalisés par un aidant habilité Aidants Connect au cours d'un mois. L'entrepôt conserve chaque mois au fil des imports, alors que le dispositif ne restitue que les six derniers mois.

- Chaque ligne concerne un seul aidant et un seul mois ; un aidant a une ligne par mois.
- Le lien avec la fiche personne se fait par l'identifiant Aidants Connect, sans contrôle automatique en base : quelques aidants n'ont pas de fiche personne correspondante.

### Ce qui est exposé aux partenaires via l'API

L'API de l'entrepôt met à disposition des partenaires, sur jeton d'accès, des vues construites à partir des objets précédents. Elles ne stockent rien : elles sont calculées à chaque consultation.

**Les lieux publiés sur la cartographie nationale** (vue `api.carto`, [fiche](api.carto.md)). Une ligne est un lieu d'inclusion numérique publié sur la cartographie nationale. Elle est consultée par le site de la cartographie nationale et par Data Inclusion.

- Chaque ligne correspond à un seul lieu du registre, accompagné de son adresse.
- Chaque lieu publié est accompagné de la liste de ses médiateurs jugés visibles ; un lieu peut n'en avoir aucun.

**Le nombre de lieux par région et par département** (vues `api.carto_region`, [fiche](api.carto_region.md), et `api.carto_departement`, [fiche](api.carto_departement.md)). Une ligne donne, pour une région ou pour un département, le nombre de lieux d'inclusion numérique visibles sur la cartographie nationale.

- Chaque ligne est un comptage des lieux du registre situés dans le territoire concerné.

**Les aidants Aidants Connect et leur structure** (vue `api.aidants_connect`, [fiche](api.aidants_connect.md)). Une ligne est une personne habilitée, ou l'ayant été, dans le dispositif Aidants Connect, avec son nombre d'accompagnements et sa structure de rattachement. La vue ne publie ni nom, ni prénom, ni coordonnées.

- Chaque ligne correspond à une seule personne de l'entrepôt.
- La structure de rattachement est la structure employeuse issue des relations d'emploi ou, à défaut, un lieu d'activité de la personne.

**Le nombre de feuilles de route** (vue `api.feuille_de_route`, [fiche](api.feuille_de_route.md)). La vue renvoie une seule ligne : le nombre total de feuilles de route de l'inclusion numérique et leur répartition par département. Une feuille de route est le document de pilotage d'une gouvernance départementale, saisi dans Mon Inclusion Numérique ; elle n'est pas reliée aux autres objets de cette page.

### Comment les sources se rejoignent

Un même lieu, une même structure ou une même personne est souvent connu de plusieurs sources, chacune avec son propre identifiant. L'entrepôt les rapproche sur une seule ligne, en conservant l'identifiant de chaque source :

- **les lieux** : un lieu du registre porte à la fois son identifiant dans la cartographie nationale et son identifiant dans la Coop ; un rapprochement quotidien propose les correspondances entre les deux, et les décisions humaines de validation ou de rejet ne sont jamais écrasées ;
- **les structures** : une structure est reconnue par son SIRET, complété par son identité légale dans le répertoire SIRENE, et conserve l'identifiant que lui donne chaque source ;
- **les personnes** : une personne à la fois conseillère numérique, médiatrice Coop et aidante Aidants Connect n'a qu'une seule fiche ; deux fiches ne sont fusionnées automatiquement que sous des conditions strictes, et chaque fusion est tracée ;
- **les adresses** : toutes les sources passent par la Base Adresse Nationale, ce qui permet de reconnaître une même adresse écrite de façons différentes.

Les règles détaillées sont présentées dans les [choix de conception](contexte.md#5-les-grands-choix-de-conception).

---

## 2. Qui est relié à quoi

| Objet | Est relié à | Nature du lien |
|---|---|---|
| Lieu d'inclusion | Adresse | Un lieu a au plus une adresse ; une adresse peut servir à plusieurs lieux. |
| Lieu d'inclusion | Personne | Plusieurs médiateurs par lieu, plusieurs lieux par médiateur (présence déclarée dans la Coop). |
| Lieu d'inclusion | Rapprochement cartographie | Un lieu peut avoir plusieurs rapprochements ; chaque rapprochement concerne un seul lieu. |
| Lieu d'inclusion | Écart avec la Coop | Un lieu peut avoir plusieurs écarts, un par information divergente. |
| Lieu d'inclusion | Activité d'accompagnement | Un lieu peut accueillir de nombreuses activités ; une activité a lieu dans au plus un lieu. |
| Lieu d'inclusion | Structure administrative | Aucun lien direct (choix de conception). |
| Structure administrative | Adresse | Une structure a au plus une adresse ; une adresse peut servir à plusieurs structures. |
| Structure administrative | Catégorie juridique | Une structure a au plus une catégorie juridique. |
| Structure administrative | Personne | Plusieurs personnes par structure, plusieurs employeurs par personne (relation d'emploi). |
| Structure administrative | Contact | Plusieurs contacts par structure, plusieurs structures par contact. |
| Structure administrative | Poste de conseiller numérique | Une structure peut porter plusieurs postes ; une ligne de poste a au plus une structure. |
| Structure administrative | Contrat de travail | Une structure peut signer plusieurs contrats ; un contrat a une seule structure. |
| Structure administrative | Attestation de labellisation | Une structure peut déposer plusieurs attestations ; une attestation concerne une seule structure. |
| Personne | Poste de conseiller numérique | Une personne peut avoir occupé plusieurs postes ; une ligne de poste a au plus un titulaire. |
| Personne | Contrat de travail | Une personne peut avoir plusieurs contrats ; un contrat concerne une seule personne. |
| Personne | Formation | Une formation concerne une seule personne ; une seule formation par personne en pratique. |
| Personne | Activité d'accompagnement | Un médiateur peut déclarer de nombreuses activités ; une activité est rattachée à au plus une fiche personne. |
| Personne | Visibilité sur la cartographie | Une ligne de visibilité par présence d'une personne dans un lieu. |
| Personne | Accompagnements mensuels Aidants Connect | Un aidant a une ligne par mois, reliée par son identifiant Aidants Connect. |
| Poste de conseiller numérique | Subvention | Un poste peut avoir une ou plusieurs subventions (une en pratique) ; une subvention concerne un seul poste. |
| Attestation de labellisation | Utilisateur de Mon Inclusion Numérique | Chaque attestation est déposée par un seul utilisateur. |
| Lieux publiés (API) | Lieu d'inclusion, adresse, visibilité | Une ligne par lieu publié, avec son adresse et ses médiateurs visibles. |
| Aidants Connect (API) | Personne, relation d'emploi, accompagnements | Une ligne par aidant, avec sa structure de rattachement et son nombre d'accompagnements. |

---

## 3. Index des fiches

### Schéma `api` — l'API REST destinée aux partenaires

| Objet | Rôle | Fiche |
|---|---|---|
| `api.carto` | Lieux d'inclusion publiés sur la cartographie nationale, avec les médiateurs visibles qui y exercent. | [api.carto.md](api.carto.md) |
| `api.carto_region` | Nombre de lieux publiés par région. | [api.carto_region.md](api.carto_region.md) |
| `api.carto_departement` | Nombre de lieux publiés par département. | [api.carto_departement.md](api.carto_departement.md) |
| `api.aidants_connect` | Aidants Connect avec leur nombre d'accompagnements, leur commune et leur structure employeuse. | [api.aidants_connect.md](api.aidants_connect.md) |
| `api.feuille_de_route` | Nombre de feuilles de route des gouvernances, au total et par département. | [api.feuille_de_route.md](api.feuille_de_route.md) |

### Schéma `main` — tables

| Objet | Rôle | Fiche |
|---|---|---|
| `main.lieu_inclusion` | Registre des lieux d'inclusion numérique, toutes origines confondues. | [main.lieu_inclusion.md](main.lieu_inclusion.md) |
| `main.lieu_appariement` | Mémoire du rapprochement entre lieux Coop et lieux de la cartographie, avec les décisions humaines. | [main.lieu_appariement.md](main.lieu_appariement.md) |
| `main.adresse` | Adresses normalisées et géolocalisées (Base Adresse Nationale), partagées par les structures et les lieux. | [main.adresse.md](main.adresse.md) |
| `main.structure_administrative` | Entités légales (SIRET ou RIDET) qui emploient, sont financées ou portent des lieux. | [main.structure_administrative.md](main.structure_administrative.md) |
| `main.contact` | Contacts des structures administratives (données à caractère personnel). | [main.contact.md](main.contact.md) |
| `main.contact_structure_administrative` | Lien entre une structure administrative et ses contacts. | [main.contact_structure_administrative.md](main.contact_structure_administrative.md) |
| `main.conum_labellisation` | Attestations de labellisation conseiller numérique d'une structure, déposées depuis MIN. | [main.conum_labellisation.md](main.conum_labellisation.md) |
| `main.groupement` | Groupements : hubs (territoire) et grands réseaux (structures). | [main.groupement.md](main.groupement.md) |
| `main.groupement_territoire` | Région ou départements attribués à un hub. | [main.groupement_territoire.md](main.groupement_territoire.md) |
| `main.groupement_structure` | Structures rattachées à un grand réseau. | [main.groupement_structure.md](main.groupement_structure.md) |
| `main.personne` | Personnes réconciliées entre sources : médiateurs, conseillers numériques, aidants Connect, coordinateurs. | [main.personne.md](main.personne.md) |
| `main.personne_affectations_emploi` | Relations d'emploi entre une personne et une structure administrative. | [main.personne_affectations_emploi.md](main.personne_affectations_emploi.md) |
| `main.ac_accompagnements_mensuels` | Nombre d'accompagnements par aidant Aidants Connect et par mois. | [main.ac_accompagnements_mensuels.md](main.ac_accompagnements_mensuels.md) |
| `main.poste` | Postes de conseiller numérique financés et attribués à une structure. | [main.poste.md](main.poste.md) |
| `main.contrat` | Contrats de travail des conseillers numériques. | [main.contrat.md](main.contrat.md) |
| `main.formation` | Formation initiale suivie par les conseillers numériques (certification, parcours, statut de sortie). | [main.formation.md](main.formation.md) |
| `main.subvention` | Subventions versées par poste de conseiller numérique, par vague de financement. | [main.subvention.md](main.subvention.md) |

### Schéma `main` — vues

| Objet | Rôle | Fiche |
|---|---|---|
| `main.personne_affectations_lieu` | Lieux d'activité déclarés par les médiateurs dans la Coop, lus en temps réel. | [main.personne_affectations_lieu.md](main.personne_affectations_lieu.md) |
| `main.personne_visibilite_carto` | Règle de visibilité d'une personne sur un lieu de la cartographie, critère par critère. | [main.personne_visibilite_carto.md](main.personne_visibilite_carto.md) |
| `main.conseiller_numerique_en_poste` | Définition unique des personnes conseillères numériques en poste (affectation idposte active). | [main.conseiller_numerique_en_poste.md](main.conseiller_numerique_en_poste.md) |
| `main.lieu_dispositifs` | Dispositifs d'un lieu, déclarés et dérivés (label « Conseillers numériques »), version publique et interne. | [main.lieu_dispositifs.md](main.lieu_dispositifs.md) |
| `main.lieu_divergences_coop` | Écarts, champ par champ, entre le registre des lieux et la fiche Coop correspondante. | [main.lieu_divergences_coop.md](main.lieu_divergences_coop.md) |
| `main.groupement_departement` | Départements couverts par un hub. | [main.groupement_departement.md](main.groupement_departement.md) |
| `main.groupement_perimetre_structure` | Structures visibles par un groupement. | [main.groupement_perimetre_structure.md](main.groupement_perimetre_structure.md) |

---

## 4. Annexe : référentiels et données territoriales

Ces tables servent de référentiels aux objets de `main` et aux vues d'exposition. Elles sont chargées depuis des sources publiques et ne font pas l'objet d'une fiche dédiée.

### Schéma `reference` — nomenclatures

| Table | Contenu |
|---|---|
| `reference.naf` | Nomenclature d'activités française (NAF, INSEE) : code, intitulés long et court. Qualifie l'activité principale des structures. |
| `reference.categories_juridiques` | Catégories juridiques des entreprises et organismes (INSEE), par code et niveau. Cible de la clé étrangère `main.structure_administrative.categorie_juridique`. |

### Schéma `admin` — découpages et indicateurs territoriaux

| Table | Contenu |
|---|---|
| `admin.region` | Régions, avec leur code, leur nom et leur contour géographique (IGN ADMIN EXPRESS). |
| `admin.departement` | Départements, rattachés à leur région, avec leur contour géographique (IGN ADMIN EXPRESS). |
| `admin.commune` | Communes, rattachées à leur département, avec leur code INSEE, leur population et leur contour géographique (IGN ADMIN EXPRESS). |
| `admin.epci` | Établissements publics de coopération intercommunale, avec leur type, leur département de rattachement et leur contour géographique. |
| `admin.commune_epci` | Appartenance des communes aux EPCI. |
| `admin.coll_terr` | Vue matérialisée de regroupement des territoires (région, département, commune) hors EPCI. Utilisée par les vues de comptage de l'API. |
| `admin.insee_cp` | Correspondance entre codes INSEE et codes postaux (base officielle des codes postaux). |
| `admin.insee_historique` | Table d'historisation des modifications des codes INSEE (création, suppression, fusion etc. des communes). |
| `admin.zonage` | Table de gestion des zonages administratifs FRR et QPV. |
| `admin.ifn_commune` | Indices de fragilité numérique communaux ([fragilite-numerique.fr](https://fragilite-numerique.fr/)). |
| `admin.ifn_departement` | Indices de fragilité numérique départementaux ([fragilite-numerique.fr](https://fragilite-numerique.fr/)). |
| `admin.icp_departement` | Indice de confiance des préfectures par département ([pilote.modernisation.gouv.fr](https://pilote.modernisation.gouv.fr/)). |

---

## 5. Vue technique des relations (pour les intégrateurs)

Cette section s'adresse aux équipes techniques qui intègrent les données de l'entrepôt : elle présente les mêmes relations sous forme de diagramme entité-relation, avec les clés de chaque table.


Le diagramme ci-dessous représente les **tables** du schéma `main`, leurs clés et leurs relations. Les traits pleins sont des clés étrangères déclarées en base ; les traits pointillés sont des liens logiques, sans contrainte en base. Les tables d'autres schémas qui sont la cible d'une clé étrangère (`reference.categories_juridiques`, `min.utilisateur`) figurent pour mémoire.

```mermaid
erDiagram
    adresse {
        int id PK
        uuid code_ban UK
        text code_insee
        text code_postal
    }
    structure_administrative {
        int id PK
        text siret UK "unique avec denomination_antenne"
        text denomination_antenne UK
        text ridet UK
        int adresse_id FK
        text categorie_juridique FK
        uuid structure_coop_id UK
        uuid structure_ac_id UK
    }
    lieu_inclusion {
        int id PK
        text structure_cartographie_nationale_id UK "identifiant public"
        uuid structure_coop_id UK
        int adresse_id FK
    }
    lieu_appariement {
        int id PK
        text carto_segment UK
        int lieu_id UK
        text statut
    }
    personne {
        int id PK
        uuid coop_id UK
        text conseiller_numerique_id UK
        int cn_pg_id UK
        int aidant_connect_id UK
    }
    personne_affectations_emploi {
        int id PK
        int personne_id FK
        int structure_administrative_id FK
        bool est_active
    }
    poste {
        int id PK
        int structure_id FK
        int personne_id FK "titulaire courant"
        text etat
    }
    contrat {
        int id PK
        int structure_id FK
        int personne_id FK
        date date_rupture
    }
    subvention {
        int id PK
        int poste_id FK
    }
    formation {
        int id PK
        int personne_id FK
    }
    contact {
        int id PK
        text fonction
    }
    contact_structure_administrative {
        int id PK
        int structure_administrative_id FK
        int contact_id FK
    }
    conum_labellisation {
        int id PK
        int structure_id FK
        int utilisateur_id FK
    }
    ac_accompagnements_mensuels {
        bigint aidant_connect_id PK
        date mois PK
        int nb_accompagnements
    }
    categories_juridiques {
        text code PK
    }
    min_utilisateur {
        int id PK
        int groupement_id FK
    }
    groupement {
        int id PK
        text type "hub ou grand_reseau"
        int structure_porteuse_id FK
    }
    groupement_territoire {
        int id PK
        int groupement_id FK
        text region_code FK
        text departement_code FK
    }
    groupement_structure {
        int structure_administrative_id PK
        int groupement_id FK
    }

    adresse |o--o{ structure_administrative : "localise"
    adresse |o--o{ lieu_inclusion : "localise"
    categories_juridiques |o--o{ structure_administrative : "qualifie"
    structure_administrative ||--o{ personne_affectations_emploi : "emploie"
    personne ||--o{ personne_affectations_emploi : "est employée"
    structure_administrative ||--o{ poste : "bénéficie"
    personne |o--o{ poste : "occupe"
    structure_administrative ||--o{ contrat : "signe"
    personne ||--o{ contrat : "signe"
    poste ||--o{ subvention : "est financé"
    personne ||--o{ formation : "suit"
    structure_administrative ||--o{ contact_structure_administrative : "a pour contact"
    contact ||--o{ contact_structure_administrative : "est contact de"
    structure_administrative ||--o{ conum_labellisation : "est labellisée"
    min_utilisateur ||--o{ conum_labellisation : "dépose"
    groupement |o--o{ min_utilisateur : "est géré par"
    groupement ||--o{ groupement_territoire : "couvre (hub)"
    groupement ||--o{ groupement_structure : "rassemble (réseau)"
    structure_administrative ||--o| groupement_structure : "est rattachée"
    structure_administrative |o--o{ groupement : "porte"
    lieu_inclusion ||..o{ lieu_appariement : "rapprochement (lien logique)"
    personne |o..o{ ac_accompagnements_mensuels : "par aidant_connect_id (lien logique)"
```

> Les types indiqués sont simplifiés pour la lisibilité ; les types exacts figurent dans chaque fiche. `min_utilisateur` désigne la table `min.utilisateur`, propriété de l'application MIN.

**Lecture du modèle**

Le modèle s'organise autour de **trois objets pivots**, reliés à une **adresse** partagée :

- la **structure administrative** (entité légale) est le point d'ancrage de tout ce qui relève de l'emploi et du financement : postes de conseiller numérique et leurs subventions, contrats de travail, relations d'emploi, contacts, attestations de labellisation ;
- la **personne** (médiateur, conseiller numérique, aidant Aidants Connect, coordinateur) est reliée aux structures par ses relations d'emploi, ses contrats et les postes qu'elle occupe, et porte ses formations ;
- le **lieu d'inclusion** est volontairement isolé des structures ([choix n° 1](contexte.md#5-les-grands-choix-de-conception)). Il n'est relié aux personnes que par la vue `main.personne_affectations_lieu`, lue en direct dans la Coop, et aux lieux de la cartographie par la table de rapprochement `main.lieu_appariement`.

Les **vues** de `main` complètent ce socle sans figurer dans le diagramme : `main.personne_affectations_lieu` (personne × lieu d'activité), `main.personne_visibilite_carto` (règle de visibilité d'une personne sur un lieu), `main.conseiller_numerique_en_poste` et `main.lieu_dispositifs` (valeurs dérivées « conseiller numérique », [DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md)) et `main.lieu_divergences_coop` (écarts entre le registre et la fiche Coop d'un lieu). Le périmètre des groupements se lit dans `main.groupement_departement` et `main.groupement_perimetre_structure` ([DS-ADR-005](../../adr/005-groupement-objet-de-l-entrepot.md)). Le nombre d'accompagnements Aidants Connect (`main.ac_accompagnements_mensuels`) est rattaché à l'aidant par son identifiant Aidants Connect, sans clé étrangère vers `main.personne`.

**Piège à connaître** : les identifiants des structures et ceux des lieux sont des entiers issus de séquences distinctes. Un même nombre peut désigner une structure et un lieu sans aucun rapport entre eux : précisez toujours de quelle table provient un identifiant.
