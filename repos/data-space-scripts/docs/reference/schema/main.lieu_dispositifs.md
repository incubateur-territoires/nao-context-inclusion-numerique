# `main.lieu_dispositifs` — Dispositifs d'un lieu, déclarés et dérivés (vue)

> **Statut** : vivant · **Public** : tech · **Mis à jour** : 2026-11-03 · **Tickets** : V198

## Rôle

Une ligne par lieu du registre ([`main.lieu_inclusion`](main.lieu_inclusion.md)). La vue donne les **dispositifs et programmes nationaux** du lieu, c'est-à-dire ceux que des sources ont déclarés plus ceux que l'entrepôt **déduit**. Aujourd'hui, la seule valeur déduite est `Conseillers numériques`.

C'est la **vue de référence** pour ce champ ([DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md)) : un consommateur qui veut savoir si un lieu est labellisé lit cette vue, pas la colonne du registre. La colonne du registre ne porte que les valeurs déclarées, et la valeur déduite n'y est jamais recopiée.

Consommateurs :

- [`api.carto`](api.carto.md), `opendata.lieux_mednum` et `opendata.lieux_geojson` lisent `dispositifs_publics` ;
- MIN lit `dispositifs_internes` (compteurs, fiche lieu, tableau de bord).

La vue est calculée à chaque lecture.

## Identité et clés

- Clé primaire : aucune (vue). `lieu_id` est unique par construction
- Clés étrangères (logiques) : `lieu_id` → `main.lieu_inclusion.id`
- Volumétrie indicative : une ligne par lieu du registre (~25 000), dont ~6 900 avec un conseiller en poste et ~6 400 avec un conseiller affiché ; parmi les lieux publiés, 5 095 sont labellisés côté public et 5 402 côté interne (base dev au 2026-11-03)
- Coût de lecture : ~50 ms pour un lieu, ~0,4 s pour un département, ~2 s pour la totalité. La vue s'appuie sur [`main.personne_visibilite_carto`](main.personne_visibilite_carto.md)

## Cycle de vie

Aucun cycle de vie propre. Le label apparaît dès qu'un conseiller en poste déclare une activité sur le lieu dans la Coop, et disparaît dès que ce n'est plus le cas : fin d'activité sur le lieu, rupture de contrat reçue du fichier Conseiller numérique, compte Coop supprimé. Pour la version publique, il disparaît aussi quand le conseiller se masque.

## Liste des champs

| Champ | Type | Obligatoire | Description courte |
|---|---|---|---|
| `lieu_id` | entier | toujours rempli | Lieu du registre |
| `dispositifs_declares` | liste de valeurs | non | Dispositifs déclarés au registre |
| `a_conseiller_numerique_en_poste` | booléen | toujours rempli | Un conseiller en poste exerce sur le lieu, masqué ou non |
| `a_conseiller_numerique_affiche` | booléen | toujours rempli | Un conseiller en poste est affiché sur la carte |
| `dispositifs_publics` | liste de valeurs | non | Déclarés + `Conseillers numériques` si affiché (carte, open data) |
| `dispositifs_internes` | liste de valeurs | non | Déclarés + `Conseillers numériques` si en poste (MIN) |

### Dispositifs déclarés — `dispositifs_declares`
- Alimenté par : `main.lieu_inclusion.dispositif_programmes_nationaux`, tel quel

Valeurs saisies ou importées par une source (fichier national, MIN). La Coop n'écrit pas cette colonne.

### Conseiller en poste sur le lieu — `a_conseiller_numerique_en_poste`
- Alimenté par : [`main.personne_visibilite_carto`](main.personne_visibilite_carto.md) (`est_cn` ET `lieu_actif` ET `compte_coop_actif`)

Vrai si au moins une personne conseillère numérique en poste (affectation `idposte` active, vue `main.conseiller_numerique_en_poste`) a une activité en cours sur ce lieu dans la Coop et un compte Coop non supprimé, **qu'elle ait choisi d'être visible ou non**. Usage interne uniquement.

### Conseiller affiché sur la carte — `a_conseiller_numerique_affiche`
- Alimenté par : `main.personne_visibilite_carto` (`est_cn` ET `expose`)

Vrai si au moins un conseiller en poste est **affiché** comme médiateur du lieu sur la cartographie. C'est la règle de l'export de la Coop. Un conseiller qui s'est masqué ne labellise pas le lieu, sans quoi le label révélerait sa présence. Implique `a_conseiller_numerique_en_poste`.

### Dispositifs publics — `dispositifs_publics`

`dispositifs_declares` auquel on ajoute `Conseillers numériques` si `a_conseiller_numerique_affiche`, sans doublon ni retrait. Sert à `api.carto` et à l'open data, et allume le logo et le filtre « Conseillers numériques » de la cartographie.
*Exemple : `{"France Services","Conseillers numériques"}`*

### Dispositifs internes — `dispositifs_internes`

`dispositifs_declares` auquel on ajoute `Conseillers numériques` si `a_conseiller_numerique_en_poste`. Sert à MIN.

## Choix de conception

- **Calculé, jamais stocké** ([DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md)) : pas d'écrivain, pas de décalage, et une séparation nette entre ce qui est déclaré et ce qui est déduit.
- **Deux drapeaux pour un même fait** : la présence d'un conseiller en poste, filtrée ou non par le choix de visibilité. La carte est publique, MIN est interne (décision du 03/11/2026).
- **Union** : un dispositif déclaré n'est jamais retiré, une source externe qui déclare `Conseillers numériques` le garde.
