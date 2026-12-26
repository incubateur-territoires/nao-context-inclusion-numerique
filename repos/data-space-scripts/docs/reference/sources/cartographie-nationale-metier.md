# Cartographie nationale — vue métier

> Version non-technique de [`cartographie-nationale.md`](cartographie-nationale.md).
> Pour les détails d'implémentation, voir la doc technique.

## En quelques mots

Le **fichier national** recense les lieux de médiation numérique décrits par les réseaux et partenaires (France Services, associations, collectivités…). L'entrepôt le recharge chaque nuit dans le registre des lieux, à côté des lieux déclarés dans la Coop et de ceux gérés dans MIN.

Ce fichier n'est donc plus la liste de tous les lieux du pays : **depuis le 27 octobre 2026, il ne contient plus ceux de la Coop ni ceux de MIN**, que le registre détient déjà. La carte publique affiche le contenu du registre, quelle que soit l'origine du lieu.

## Quelles données ramenées ?

Environ 12 800 lieux : nom, adresse, coordonnées de contact, horaires, services, publics accueillis, modalités d'accès, et l'identifiant national de chaque lieu.

## D'où viennent les données ?

Le fichier est publié sur data.gouv par l'outil national mednum-cli, qui agrège et dédoublonne lui-même les sources partenaires. L'entrepôt le télécharge chaque nuit à 1 h, via la chaîne de validation automatisée. Il n'exécute plus mednum-cli et n'ajoute pas d'enrichissement au moment de l'import : l'adresse et son code commune viennent du fichier.

## Règles métier importantes

### Ce qu'on sait d'un lieu n'est pas ce qu'on a décidé pour lui

Le fichier national peut mettre à jour les **informations** d'un lieu, mais il ne décide de son **affichage** que pour les lieux que personne n'a jamais gérés :

| Lieu | Informations | Affichage sur la carte |
|---|---|---|
| **Externe** (jamais géré dans la Coop ni dans MIN) | Mises à jour par le fichier | Présent au fichier = affiché ; absent = retiré, sans être effacé |
| **Géré dans MIN** | Mises à jour par le fichier s'il est plus récent | Décidé dans MIN uniquement |
| **Déclaré dans la Coop** | Jamais écrites par le fichier | Décidé dans la Coop ou dans MIN |

Le fichier ne fait jamais réapparaître un lieu supprimé.

### Rapprocher plutôt que dupliquer

Chaque lieu du fichier est comparé au registre avant toute création. Une mémoire des rapprochements déjà établis garde le lien avec les lieux de la Coop sortis du fichier, ce qui évite de les recréer en double. Chaque jour, un traitement propose de nouveaux rapprochements entre lieux de la Coop et lieux du fichier ; une partie est validée par un humain dans MIN.

### L'information la plus récente gagne, avec une limite connue

Quand le fichier est plus récent qu'une fiche, c'est tout le bloc d'informations du lieu qui est réécrit, et non champ par champ. Une information absente du fichier peut donc effacer celle qu'on connaissait ; seule l'adresse est protégée. Cette limite est constatée et non corrigée.

### Contrôles à l'import

- **Volume** : l'import s'arrête si le fichier contient beaucoup moins de lieux qu'attendu (moins de 80 % des lieux externes), pour qu'un fichier tronqué ne retire pas des milliers de lieux de la carte.
- **Rejets** : un lieu sans code commune, ou dont l'identifiant dépasse 2 000 octets, n'est pas intégré. Il est conservé à part pour investigation.

## Pour aller plus loin

- Pourquoi un lieu s'affiche ou non, et délais de mise à jour : [guide support](../regles/cycle-de-vie-lieux-personnes-support.md)
- Règles détaillées : [`cycle-de-vie-lieux-personnes.md`](../regles/cycle-de-vie-lieux-personnes.md)
- Documentation technique : [`cartographie-nationale.md`](cartographie-nationale.md)
- Historique global : [`CHANGELOG-metier.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CHANGELOG-metier.md)
