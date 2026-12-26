# `main.personne_visibilite_carto` — Règle de visibilité des médiateurs sur la cartographie nationale (vue)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-11-03 · **Tickets** : #2126

## Rôle
Une ligne correspond à **un couple personne × lieu** issu de [`main.personne_affectations_lieu`](main.personne_affectations_lieu.md), et indique si cette personne peut être **affichée comme médiatrice ou médiateur de ce lieu sur la cartographie nationale**. Chaque critère de la règle est exposé dans sa propre colonne, avec le verdict (`expose`) et, en cas de refus, le premier motif d'exclusion.

C'est une **vue** calculée en temps réel ; elle lit la fiche personne de l'entrepôt, les affectations d'emploi et, en direct, le compte et le profil de médiateur dans le schéma `coop`, schéma propre de l'application Coop dans la même base. Son seul consommateur applicatif est [`api.carto`](api.carto.md), qui agrège par lieu les lignes `expose = true` pour constituer la liste des médiateurs affichés (nom, prénom, label, adresse électronique ; le téléphone n'est plus publié depuis V204). Elle sert aussi de support de contrôle (compter les exclusions par motif, vérifier un cas). Elle n'est pas accessible à l'agent Nao.

> **Données à caractère personnel.** Cette vue contient nom, prénom, adresse électronique et téléphone professionnels. Elle est interne ; seules les lignes `expose = true` sont publiées, via `api.carto`, et seulement pour des lieux eux-mêmes publiés — sans le téléphone (V204).

## Identité et clés
- Clé primaire : aucune déclarée (vue). Le couple `(personne_id, lieu_id)` est unique par construction
- Clés uniques : `(personne_id, lieu_id)` (par construction)
- Clés étrangères (logiques) : `personne_id` → `main.personne.id` ; `lieu_id` → `main.lieu_inclusion.id`
- Volumétrie indicative : ~14 600 lignes, ~3 900 personnes ; ~9 700 lignes avec `expose = true` (base dev au 2026-10-22). Ces chiffres ignorent les critères propres au lieu : le périmètre réellement servi par `api.carto` est plus restreint

## Cycle de vie
La vue n'a pas de cycle de vie propre : chaque lecture applique la règle à l'état courant des sources. Un changement fait par le médiateur dans la Coop (masquage, choix de visibilité après une rupture, modification de coordonnées, fin d'activité dans un lieu) est pris en compte immédiatement par la vue, et sur la carte au rafraîchissement suivant de son cache.

La règle s'écrit :

```
expose = lieu_actif ET compte_coop_actif ET visible_coop ET emploi_autorise
         ET NON rupture_sans_choix
```

Les critères **côté lieu** (lieu référencé sur la cartographie nationale, non masqué, non supprimé) ne sont pas dans cette vue : ils sont appliqués par `api.carto`.

Référence complète, mesures et historique : [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md) § 3.5 et § 3.7 ; vulgarisation : [`visibilite-api-carto-20260914.md`](../regles/visibilite-api-carto-20260914.md). La spécification exécutable de la règle est le jeu de cas `tests/carto/cas_visibilite.yml`.

## Choix de conception
- **Lire la vérité Coop en direct** : visibilité choisie, qualité de médiateur, adresse et téléphone sont lus dans le compte Coop au moment de la lecture, et non dans une copie dans `main.personne` qui s'était figée en août 2026 et servait des coordonnées périmées (V164 ; le schéma `coop` est le schéma propre de l'application Coop, [DS-ADR-001](../../adr/001-entrepot-plateforme-applications-au-dessus.md)).
- **Une règle, une vue, un motif** : la règle était auparavant recalculée dans `api.carto` ; elle est isolée ici, critère par critère, avec un motif d'exclusion lisible, pour être interrogeable et testable (V165).
- **La suppression logique de la personne ne compte pas** : un essai d'exclusion sur `main.personne.deleted_at` (V170) retirait de la carte des professionnels en poste, ce marqueur n'étant qu'une trace laissée par une source. Il a été annulé le jour même (V171) ; la colonne `personne_active` est conservée à titre informatif.
- **Coordonnées professionnelles uniquement** : l'adresse publiée est celle du compte Coop, à défaut l'adresse professionnelle du dossier CoNum ; l'adresse personnelle n'est jamais utilisée (V170).
- **Le choix de la personne prime** : une personne qui s'est masquée dans la Coop n'apparaît sur aucun lieu, quel que soit son statut.
- **Être conseiller numérique ou l'avoir été** : `est_cn` (affectation `idposte` active, même règle que la Coop) décide du libellé ; `a_ete_cn` (identifiant CoNum renseigné, jamais effacé) ne sert qu'au critère 4. Jusqu'à V196, un seul drapeau portait le second sens sous le nom du premier, si bien qu'un ex-conseiller resté médiateur était publié comme « Conseiller Numerique ».
- **Après une rupture, la personne doit confirmer** : la fin de contrat CoNum arrive en différé par le fichier CoNum, et l'emploi déclaré dans la Coop n'est souvent pas clos. Plutôt que de deviner, la règle masque la personne jusqu'à ce qu'elle confirme sa visibilité ; la Coop lui pose la question par un écran bloquant, selon **la même règle** écrite des deux côtés (V186, #2126 ; Coop : PR coop-mediation-numerique #683).

## Liste des champs
Les champs en **gras suivis d'une \*** sont obligatoires (NOT NULL sans défaut). S'agissant d'une vue, aucune colonne n'est techniquement obligatoire ; la colonne « Obligatoire » indique le remplissage effectif.

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| [`personne_id`](#personne-personne_id) | entier | toujours rempli | Personne |
| [`lieu_id`](#lieu-lieu_id) | entier | toujours rempli | Lieu d'inclusion |
| [`prenom`](#prénom-prenom) | texte | non | Prénom (donnée personnelle) |
| [`nom`](#nom-nom) | texte | non | Nom (donnée personnelle) |
| [`lieu_actif`](#critère-1-présence-en-cours-lieu_actif) | booléen | toujours rempli | Critère 1 : présence en cours dans le lieu |
| [`compte_coop_actif`](#critère-2-compte-coop-actif-compte_coop_actif) | booléen | toujours rempli | Critère 2 : compte Coop non supprimé |
| [`visible_coop`](#critère-3-non-masqué-visible_coop) | booléen | toujours rempli | Critère 3 : la personne ne s'est pas masquée |
| [`est_cn`](#profil-conseiller-numérique-est_cn) | booléen | toujours rempli | Profil conseiller numérique |
| [`est_ac`](#profil-aidant-aidants-connect-actif-est_ac) | booléen | toujours rempli | Profil aidant Aidants Connect actif |
| [`a_emploi_actif_non_ac`](#emploi-actif-hors-aidants-connect-a_emploi_actif_non_ac) | booléen | toujours rempli | Emploi actif hors Aidants Connect |
| [`emploi_autorise`](#critère-4-situation-demploi-compatible-emploi_autorise) | booléen | toujours rempli | Critère 4 : situation d'emploi compatible |
| [`expose`](#verdict-expose) | booléen | toujours rempli | Verdict : affichable sur la carte |
| [`motif_exclusion`](#motif-dexclusion-motif_exclusion) | texte | non | Premier critère en défaut |
| [`label`](#labels-label) | liste de textes | toujours rempli | Labels affichés |
| [`email`](#adresse-électronique-publiée-email) | texte | non | Adresse électronique publiée (donnée personnelle) |
| [`telephone`](#téléphone-non-publié-telephone) | texte | non | Téléphone du médiateur, interne, non publié depuis V204 (donnée personnelle) |
| [`personne_active`](#informatif-absence-de-marqueur-de-suppression-personne_active) | booléen | toujours rempli | Informatif : absence de marqueur de suppression |
| [`derniere_rupture`](#dernière-rupture-derniere_rupture) | date | non | Dernière date de rupture passée |
| [`rupture_sans_choix`](#critère-5-rupture-sans-choix-de-visibilité-rupture_sans_choix) | booléen | toujours rempli | Critère 5 : rupture non suivie d'un choix de visibilité |
| [`a_ete_cn`](#a-été-ou-est-conseiller-numérique-a_ete_cn) | booléen | toujours rempli | A été ou est conseiller numérique |

### Personne — `personne_id`
- Type : entier · Remplissage : toujours rempli
- Alimenté par : [`main.personne_affectations_lieu`](main.personne_affectations_lieu.md) · Lien : [`main.personne.id`](main.personne.md)

Personne concernée. Seules les personnes disposant d'un compte Coop et d'un profil de médiateur Coop figurent dans la vue.
*Exemple : 12345*

### Lieu — `lieu_id`
- Type : entier · Remplissage : toujours rempli
- Alimenté par : [`main.personne_affectations_lieu`](main.personne_affectations_lieu.md) · Lien : `main.lieu_inclusion.id`

Lieu d'inclusion auquel la personne est rattachée. Une personne présente dans plusieurs lieux a une ligne par lieu, chacune avec son propre verdict.
*Exemple : 8842*

### Prénom — `prenom`
- Type : texte · Remplissage : facultatif
- Alimenté par : `main.personne.prenom` · Lien : —

**Donnée à caractère personnel.** Prénom de la personne, tel que connu de l'entrepôt (et non du compte Coop). Publié sur `api.carto` uniquement si `expose = true` et si le lieu est publié.
*Exemple : Camille (fictif)*

### Nom — `nom`
- Type : texte · Remplissage : facultatif
- Alimenté par : `main.personne.nom` · Lien : —

**Donnée à caractère personnel.** Nom de la personne, tel que connu de l'entrepôt. Même règle de publication que le prénom.
*Exemple : Exemple (fictif)*

### Critère 1 — présence en cours — `lieu_actif`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : `main.personne_affectations_lieu.est_active` · Lien : —

`true` si la personne a au moins une période d'activité en cours dans ce lieu selon la Coop (non supprimée, sans date de fin passée).
*Exemple : true*

### Critère 2 — compte Coop actif — `compte_coop_actif`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : compte utilisateur Coop, lu en direct · Lien : —

`true` si le compte Coop de la personne n'est pas supprimé.
*Exemple : true*

### Critère 3 — non masqué — `visible_coop`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : drapeau de visibilité du profil médiateur Coop, lu en direct · Lien : —

`true` sauf si la personne a explicitement choisi, dans la Coop, de ne pas apparaître publiquement (drapeau à faux). Un drapeau absent vaut visible. C'est la traduction directe du choix de la personne ; il remplace la colonne figée `main.personne.is_visible`.
*Exemple : true*

### Profil conseiller numérique — `est_cn`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : [`main.conseiller_numerique_en_poste`](main.conseiller_numerique_en_poste.md), définition unique depuis V198 (au moins un emploi actif de source `idposte`) · Lien : dispositif Conseiller numérique

`true` si la personne est **actuellement** conseillère ou conseiller numérique : elle a une affectation `idposte` active, c'est-à-dire un contrat CoNum non rompu. C'est la règle de la Coop. Ce champ décide du libellé `Conseiller Numerique` (V196 ; avant V196, il valait « identifiant CoNum renseigné », sens repris par [`a_ete_cn`](#a-été-ou-est-conseiller-numérique-a_ete_cn)).
*Exemple : true*

### Profil aidant Aidants Connect actif — `est_ac`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : [`main.personne_affectations_emploi`](main.personne_affectations_emploi.md) (au moins un emploi actif de source `aidants-connect`) · Lien : Aidants Connect

`true` si la personne a une habilitation Aidants Connect active dans au moins une structure.
*Exemple : false*

### Emploi actif hors Aidants Connect — `a_emploi_actif_non_ac`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : `main.personne_affectations_emploi` (au moins un emploi actif de source `idposte` ou `coop`) · Lien : —

`true` si la personne a au moins un emploi en cours déclaré par le fichier CoNum ou par la Coop.
*Exemple : true*

### Critère 4 — situation d'emploi compatible — `emploi_autorise`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : calcul · Lien : —

Vrai dans l'un des trois cas suivants :
- la personne est aidante Connect active (`est_ac`) ;
- la personne est ou a été conseillère numérique (`a_ete_cn`) **et** a un emploi actif hors Aidants Connect ;
- la personne n'a jamais été conseillère numérique et n'est pas aidante Connect (autre médiateur, sans condition d'emploi).

Ce critère écarte essentiellement les conseillers numériques qui n'ont plus d'emploi en cours. Un conseiller dont le contrat est rompu mais dont l'emploi Coop n'a pas été clos reste autorisé ici ; c'est le critère 5 (`rupture_sans_choix`) qui le traite.
*Exemple : true*

### Verdict — `expose`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : calcul (`lieu_actif` ET `compte_coop_actif` ET `visible_coop` ET `emploi_autorise` ET NON `rupture_sans_choix`) · Lien : —

`true` si la personne peut être affichée comme médiatrice de ce lieu. `api.carto` ne retient que ces lignes, puis applique ses propres critères sur le lieu.
*Exemple : true*

### Motif d'exclusion — `motif_exclusion`
- Type : texte · Remplissage : vide si `expose = true`
- Alimenté par : calcul · Lien : —

Premier critère en défaut, évalué dans l'ordre : lieu, compte, masquage, rupture sans choix, emploi. Une ligne ne porte qu'un seul motif même si plusieurs critères sont en défaut.
- `lieu_inactif` : plus de période d'activité en cours dans ce lieu ;
- `compte_coop_supprime` : compte Coop supprimé ;
- `masque_coop` : la personne a choisi de ne pas apparaître ;
- `rupture_sans_choix_visibilite` : contrat rompu, plus de contrat en cours, et pas de choix de visibilité depuis la rupture ;
- `cn_sans_emploi_actif` : conseiller numérique sans emploi en cours.

Valeurs possibles : `lieu_inactif` | `compte_coop_supprime` | `masque_coop` | `rupture_sans_choix_visibilite` | `cn_sans_emploi_actif` (ou vide)
*Exemple : masque_coop*

### Labels — `label`
- Type : liste de textes · Remplissage : toujours rempli
- Alimenté par : calcul à partir de `est_cn` et `est_ac` · Lien : —

Labels affichés à côté du médiateur sur la carte, dans cet ordre : `Conseiller Numerique` si conseiller numérique en poste (`est_cn`), `Aidant Connect` si aidant actif, et `Médiateur numérique` si ni l'un ni l'autre — c'est le cas d'un ancien conseiller qui exerce toujours. Les libellés sont restitués tels quels (sans accent sur « Numerique » pour le premier).

Valeurs possibles : `{Conseiller Numerique}` | `{Aidant Connect}` | `{Conseiller Numerique,Aidant Connect}` | `{Médiateur numérique}`
*Exemple : {Conseiller Numerique,Aidant Connect}*

### Adresse électronique publiée — `email`
- Type : texte · Remplissage : facultatif
- Alimenté par : adresse du compte Coop lue en direct ; à défaut, `main.personne.contact` clé `idposte` / `mail_pro` · Lien : —

**Donnée à caractère personnel** (coordonnée professionnelle). Adresse affichée sur la carte pour joindre le médiateur. Seuls des champs professionnels sont utilisés : l'adresse personnelle du dossier CoNum n'est jamais retenue (V170). Publiée uniquement si `expose = true`. Pour la corriger, la personne modifie son compte Coop.
*Exemple : prenom.nom@exemple.fr (fictif)*

### Téléphone (non publié) — `telephone`
- Type : texte (format international) · Remplissage : facultatif
- Alimenté par : téléphone du compte Coop lu en direct, normalisé au format international (+33…) ; à défaut, `main.personne.contact` clé `idposte` / `telephone` · Lien : —

**Donnée à caractère personnel.** **Plus publié depuis V204 (10/12/2026, #2431)** : `api.carto` ne le reprend pas, car ce numéro remonte de ProConnect et est souvent personnel. La colonne reste dans la vue, à usage interne. Un numéro que la normalisation ne reconnaît pas comme valide est écarté. *(Le repli sur le dossier CoNum vise une sous-clé `telephone` qui n'est pas observée en base à ce jour : en pratique, seul le téléphone Coop est publié.)*
*Exemple : +33100000000 (fictif)*

### Informatif — absence de marqueur de suppression — `personne_active`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : `main.personne.deleted_at` vide · Lien : —

**Informatif uniquement : ne conditionne pas `expose`** (V171). Vaut `false` si une source a posé un marqueur de suppression sur la fiche personne ; ce marqueur ne signifie pas que la personne a cessé son activité (voir [`main.personne.deleted_at`](main.personne.md#marqueur-de-suppression-deleted_at)). Colonne conservée pour ne pas casser `api.carto`, qui dépend de la vue.
*Exemple : true*

### Dernière rupture — `derniere_rupture`
- Type : date · Remplissage : facultatif
- Alimenté par : `main.contrat.date_rupture` · Lien : dispositif Conseiller numérique

Date de rupture la plus récente parmi les contrats de la personne, en ne retenant que les dates déjà passées (au plus tard aujourd'hui, jour calendaire de Paris). Vide si la personne n'a aucune rupture passée (V186).
*Exemple : 2026-09-01*

### Critère 5 — rupture sans choix de visibilité — `rupture_sans_choix`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : `main.contrat` et date du choix de visibilité du profil médiateur Coop, lue en direct · Lien : —

`true` si les trois conditions sont réunies (V186) :
- la personne a au moins une rupture passée (`derniere_rupture` renseignée) ;
- elle n'a aucun contrat en cours : un contrat est en cours si sa date de début est vide ou passée et s'il n'a pas de rupture passée (la date de fin prévue est ignorée) ;
- elle n'a pas choisi sa visibilité dans la Coop depuis minuit, heure de Paris, le jour de `derniere_rupture` (aucun choix, ou choix antérieur).

Tant que ce critère est vrai, la personne n'est pas affichée, et la Coop lui demande à la connexion si elle exerce encore ; sa réponse, comme tout réglage de visibilité, enregistre la date du choix. La Coop applique exactement la même règle. Au lancement, aucun choix n'était enregistré : toutes les personnes concernées ont été masquées en attendant leur réponse.
*Exemple : false*

### A été ou est conseiller numérique — `a_ete_cn`
- Type : booléen · Remplissage : toujours rempli
- Alimenté par : `main.personne` (`conseiller_numerique_id` ou `cn_pg_id` renseigné) · Lien : dispositif Conseiller numérique

`true` si l'un des identifiants CoNum de la personne est renseigné. Ces identifiants ne sont jamais effacés : le champ vaut donc aussi pour une personne sortie du dispositif. Il ne sert qu'au critère 4 (`emploi_autorise`), qui exige d'un conseiller, même ancien, un emploi actif. Colonne ajoutée par V196, en fin de vue.
*Exemple : true*
