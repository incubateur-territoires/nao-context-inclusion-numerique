# `main.contact` — Contact de structure

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-10-22 · **Tickets** : —

## Rôle

Une ligne représente une **personne à contacter au sein d'une structure administrative** : référent du tableau de pilotage Conseiller numérique, élu ou dirigeant, référent de la gouvernance France Numérique Ensemble, interlocuteur en préfecture… Malgré son nom, cette table ne contient **pas** des coordonnées génériques d'organisation : chaque ligne associe un nom, un prénom et une adresse électronique **nominatifs**. Ce sont des **données à caractère personnel**, réservées aux usages de gestion du programme et jamais exposées publiquement.

La table a été créée en V047 pour remplacer le champ JSON `contact` de l'ancienne table des structures. Le rattachement à une ou plusieurs structures passe par la table de liaison [`main.contact_structure_administrative`](main.contact_structure_administrative.md).

Elle est alimentée par l'import des postes Conseiller numérique (`schema-idPoste.py`, référents du tableau de pilotage) et par l'application **MIN** (ajout, modification, suppression des contacts d'une structure, contacts des membres de gouvernance). Elle est lue par MIN et, **sans aucune donnée d'identité** (seuls la fonction et le drapeau FNE restent visibles), par l'outil d'analyse Nao via `llm.contact`.

## Identité et clés

- Clé primaire : `id` (entier attribué automatiquement)
- Clés uniques : aucune contrainte en base. L'import Conseiller numérique évite les doublons en vérifiant le quadruplet (adresse électronique, nom, prénom, fonction) avant insertion.
- Clés étrangères : aucune
- Tables qui pointent vers celle-ci : [`main.contact_structure_administrative`](main.contact_structure_administrative.md) (suppression en cascade)
- Volumétrie indicative : ~5 780 lignes (base dev au 2026-10-22)

## Cycle de vie

- **Création** : à chaque import du fichier des postes Conseiller numérique, un contact est créé pour chaque référent nouveau (fonction `Référent tableau de pilotage`) puis rattaché à sa structure. MIN crée les contacts saisis dans l'interface (fiche structure, gouvernance). Une partie du stock provient de la reprise initiale V047 (contacts des membres de gouvernance de MIN et contacts JSON des anciennes structures).
- **Mise à jour** : par MIN uniquement. L'import Conseiller numérique ne met jamais à jour un contact existant : un changement d'adresse ou de nom produit un nouveau contact.
- **Suppression** : **physique** (pas de suppression logique). MIN supprime le rattachement puis le contact ; la suppression d'un contact entraîne celle de ses rattachements. Un contact peut subsister sans rattachement (cas marginal : 2 lignes en base dev).
- Les modifications faites depuis MIN sont journalisées dans `source.min__evenements` (voir [`cycle-de-vie-structures-membres.md`](../regles/cycle-de-vie-structures-membres.md#2-qui-a-fait-quoi-et-quand)).

## Choix de conception

- **Table de personnes, pas de coordonnées d'organisation** : les coordonnées **publiques** d'une structure (standard téléphonique, adresse générique, site internet) vivent sur le lieu d'inclusion ([`main.lieu_inclusion`](main.lieu_inclusion.md)) et, pour l'héritage, dans le champ `contact` de [`main.structure_administrative`](main.structure_administrative.md). `main.contact` ne porte que des interlocuteurs nommés — distinction rappelée dans la frontière « personne / organisation » appliquée au schéma `llm` (V102).
- **Relation plusieurs-à-plusieurs** : une même personne peut être contact de plusieurs structures (cas fréquent : un référent tableau de pilotage pour plusieurs établissements d'un réseau, environ 170 contacts dans ce cas), d'où la table de liaison plutôt qu'une clé étrangère — V047.
- **Pas de clé naturelle en base** : faute d'identifiant stable fourni par les sources, l'unicité n'est assurée que par l'import, sur (adresse, nom, prénom, fonction). Des doublons apparents (même personne, fonction différente) sont donc possibles et voulus : la fonction décrit le **rôle** tenu auprès de la structure.
- **Masquage pour l'analyse** : l'outil Nao n'a pas accès à la table ; la vue `llm.contact` n'en expose que `id`, `fonction`, `est_referent_fne` et les dates — V102.
- **Champs obligatoires mais parfois inconnus** : `nom`, `prenom`, `email` sont obligatoires. Lorsque le fichier source ne fournit pas le nom ou le prénom, l'import inscrit la mention `Non renseigné` ; téléphone et fonction ont pour défaut une chaîne vide.

## Liste des champs

Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut).

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`id`](#identifiant-id) | entier | auto | Identifiant interne |
| [`nom`](#nom-nom) | texte (255) | **oui** | Nom de la personne (donnée personnelle) |
| [`prenom`](#prénom-prenom) | texte (255) | **oui** | Prénom de la personne (donnée personnelle) |
| [`email`](#adresse-électronique-email) | texte (255) | **oui** | Adresse électronique (donnée personnelle) |
| [`telephone`](#téléphone-telephone) | texte (20) | non (défaut vide) | Téléphone (donnée personnelle) |
| [`fonction`](#fonction-fonction) | texte (255) | non (défaut vide) | Rôle tenu auprès de la structure |
| [`est_referent_fne`](#référent-france-numérique-ensemble-est_referent_fne) | booléen | non (défaut `false`) | Référent France Numérique Ensemble |
| [`created_at`](#date-de-création-created_at) | horodatage | non | Date de création |
| [`updated_at`](#date-de-modification-updated_at) | horodatage | non | Date de modification |

### **Identifiant** — `id`
- Type : entier · Remplissage : attribué automatiquement par la base
- Alimenté par : séquence interne

Identifiant technique du contact, repris par la table de liaison.

*Exemple : 1520*

### **Nom\*** — `nom`
- Type : texte (255) · Remplissage : obligatoire
- Alimenté par : fichier des postes Conseiller numérique (nom du référent), saisie MIN · Lien : —

Nom de famille de la personne. **Donnée à caractère personnel, non exposée publiquement** ; absente de la vue d'analyse `llm.contact`. Vaut `Non renseigné` lorsque la source ne le fournit pas (environ 1 120 contacts en base dev).

*Exemple : non communiqué (donnée personnelle)*

### **Prénom\*** — `prenom`
- Type : texte (255) · Remplissage : obligatoire
- Alimenté par : fichier des postes Conseiller numérique (prénom du référent), saisie MIN · Lien : —

Prénom de la personne. **Donnée à caractère personnel, non exposée publiquement.** Vaut `Non renseigné` lorsque la source ne le fournit pas (environ 1 120 contacts en base dev).

*Exemple : non communiqué (donnée personnelle)*

### **Adresse électronique\*** — `email`
- Type : texte (255) · Remplissage : obligatoire
- Alimenté par : fichier des postes Conseiller numérique (adresse du gestionnaire et adresses complémentaires du référent), saisie MIN · Lien : —

Adresse électronique de la personne, le plus souvent professionnelle et nominative. **Donnée à caractère personnel, non exposée publiquement.** Toujours renseignée en base dev. Sert, avec le nom, le prénom et la fonction, à reconnaître un contact déjà connu lors de l'import ; MIN s'en sert aussi pour retrouver les contacts d'un membre de gouvernance.

*Exemple (fictif) : prenom.nom@exemple.fr*

### **Téléphone** — `telephone`
- Type : texte (20) · Remplissage : facultatif · Défaut : chaîne vide
- Alimenté par : fichier des postes Conseiller numérique, saisie MIN · Lien : —

Numéro de téléphone de la personne. **Donnée à caractère personnel, non exposée publiquement.** Vide pour environ la moitié des contacts (et pour la quasi-totalité des référents France Numérique Ensemble).

*Exemple (fictif) : +33100000000*

### **Fonction** — `fonction`
- Type : texte (255) · Remplissage : facultatif · Défaut : chaîne vide
- Alimenté par : valeur fixe de l'import Conseiller numérique ; saisie libre MIN · Lien : —

Rôle tenu par la personne auprès de la structure. C'est le **seul attribut descriptif exposé** à l'outil d'analyse. Les valeurs sont libres (casse et genre variables) ; les plus fréquentes sont :

- `Référent tableau de pilotage` — posée par l'import Conseiller numérique (un peu plus de la moitié des contacts) ;
- `contact structure` — reprise des anciens contacts JSON des structures (V047) ;
- `Préfecture de département`, `Contact FNE` — contacts de gouvernance ;
- fonctions de direction ou de mandat : `Président`, `Présidente`, `Directeur`, `Directrice`, `Maire`, `DGS`, `DSI`, `Coordinatrice`, `Chargée de mission`, `Conseiller numérique`…

*Exemple : Directrice*

### **Référent France Numérique Ensemble** — `est_referent_fne`
- Type : booléen · Remplissage : facultatif · Défaut : `false`
- Alimenté par : MIN (contacts de gouvernance) ; reprise V047 · Lien : gouvernances territoriales France Numérique Ensemble (MIN)

Vrai si le contact est un interlocuteur désigné dans le cadre des gouvernances territoriales France Numérique Ensemble (feuilles de route de l'inclusion numérique), gérées dans MIN. Les contacts de gouvernance repris à la création de la table l'ont été avec la valeur vraie. MIN filtre sur ce drapeau pour afficher les référents d'une structure *(rôle exact attendu du référent à confirmer côté MIN)*. Environ 2 470 contacts concernés en base dev.

*Exemple : true*

### **Date de création** — `created_at`
- Type : horodatage · Remplissage : facultatif · Défaut : date et heure d'insertion
- Alimenté par : base de données · Lien : —

Date d'insertion du contact. Les contacts repris lors de la création de la table portent la date de cette reprise (mars 2026).

*Exemple : 2026-03-03 07:27:56*

### **Date de modification** — `updated_at`
- Type : horodatage · Remplissage : facultatif · Défaut : date et heure d'insertion
- Alimenté par : écritures MIN · Lien : —

Date de dernière modification. Aucun déclencheur automatique n'est posé sur cette table : la date n'est mise à jour que si l'application qui écrit la renseigne ; à défaut, elle reste égale à la date de création.

*Exemple : 2026-10-14 07:49:23*
