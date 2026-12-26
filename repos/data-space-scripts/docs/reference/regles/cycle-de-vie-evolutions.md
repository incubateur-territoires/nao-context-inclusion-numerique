# Cycle de vie des lieux et des personnes — évolutions des règles

*Quand une règle a changé, ce qu'elle disait avant, et pourquoi.*

> **À quoi sert ce document.** Les trois documents du cycle de vie
> ([référence](cycle-de-vie-lieux-personnes.md),
> [support](cycle-de-vie-lieux-personnes-support.md),
> [preuves](cycle-de-vie-lieux-personnes-preuves.md)) décrivent l'état **actuel**
> des règles. Celui-ci porte leur histoire, pour qu'elle n'encombre pas leur
> lecture.
>
> On vient y chercher trois choses : savoir si une règle qu'on croyait connaître
> a changé depuis, retrouver ce qu'elle disait avant pour interpréter des données
> anciennes, et comprendre **pourquoi** elle a changé avant d'envisager de la
> défaire.

## Ce qu'on trouve ici, et ce qu'on ne trouve pas

| | où |
|---|---|
| Une règle **en vigueur**, avec la date depuis laquelle elle s'applique | dans les documents de référence — la date y qualifie la règle, elle n'est pas de l'historique |
| La date à laquelle une preuve a été **vérifiée** (« mesuré le », « relu le ») | dans la matrice de preuve — elle fait la force de la preuve |
| Ce qu'une règle disait **avant**, les essais annulés, les corrections de corrections | **ici** |
| Le détail d'une **livraison** (migration, contenu d'une MR) | dans [`CHANGELOG.md`](https://gitlab.com/incubateur-territoires/startups/data-space-societe-numerique/scripts/-/blob/main/CHANGELOG.md) et `CHANGELOG-metier.md` |

La différence avec les changelogs tient en une phrase : ils sont organisés **par
livraison** et couvrent tout le dépôt ; ce document est organisé **par règle**.
La question « cette règle a changé quand, et elle disait quoi avant » n'a pas de
réponse lisible dans un journal de livraisons.

La colonne **Règle** renvoie à l'identifiant du manifeste
[`cycle-de-vie.gardes.yml`](cycle-de-vie.gardes.yml) quand il en existe un.

---

## 2026

| Date | Règle | Ce qui a changé | Pourquoi | Référence |
|---|---|---|---|---|
| 03/11 | L-17, P-02 | **Une valeur dérivée se calcule dans une vue de référence, jamais stockée** : `main.conseiller_numerique_en_poste` devient l'unique définition du conseiller en poste ; `main.lieu_dispositifs` porte les dispositifs déclarés + dérivés, en version publique (conseiller affiché) et interne (conseiller en poste, masqué ou non, pour MIN). Aucune valeur publiée ne change | La règle était écrite trois fois et le label deux fois ; MIN ne voyait pas le label | V198, [DS-ADR-004](../../adr/004-valeur-derivee-calculee-jamais-stockee.md) |
| 03/11 | L-17 | Le label de lieu **« Conseillers numériques » est dérivé à la publication** (`api.carto`, open data) dès qu'un conseiller en poste est affiché ; il n'est pas écrit au registre | Il venait de l'export de la Coop via le fichier national, et avait disparu de tous les lieux après la bascule sur le fichier hors Coop (27/10). MIN ne le voit pas (registre non écrit) | V197 |
| 03/11 | P-02 | Le libellé **« Conseiller Numerique »** d'un médiateur exige une affectation idposte **active** ; avant, un identifiant CoNum suffisait, même après la fin du contrat | L'ancien drapeau voulait dire « a été ou est CN » : 121 ex-conseillers étaient publiés comme conseillers. Il survit sous `a_ete_cn`, pour le seul critère d'emploi | V196 |
| 02/11 | L-05, L-07 | Les chiffres de l'effet de V192 sur `api.carto` et l'opendata passent de 18 908 → 19 617 (+709) à **18 595 → 19 306 (+711)** | Les premiers étaient une mesure de **développement** publiée comme un résultat de production. La rectification du 30/10 avait atteint le changelog et l'ADR-003, pas le § 2.4 ni le guide support | #2212, !1055 |
| 02/11 | — | Le § 2.5 dit que les spécifications exécutables **ne sont pas lancées par la CI** | Aucun job de `.gitlab-ci.yml` n'exécute `tests/`. Une assertion peut être verte en développement et fausse en production, ce qui est arrivé. La matrice le portait déjà (A-01), le document de référence non | #2212, !1055 |
| 28/10 | L-05 | Côté Coop, la transmission vers le fichier national n'exige plus **« au moins un médiateur visible exerce encore »**. Restent l'adresse reconnue par la BAN et au moins un service | « Tout lieu est affiché, sauf si un utilisateur a décidé de le masquer » — règle commune aux sources de la cartographie nationale. Conséquence combinée avec V192 : un lieu Coop partagé est publié **même sans médiateur en activité**, cas de 702 des 710 lieux arrivés le 29/10 | #2198 (coop-mediation-numerique) |
| 30/10 | L-15 | Les identifiants mednum faits uniquement de segments Coop sont **vidés** (6 239 en production) | Ces lieux n'existent que dans la Coop : leur identifiant national était une clef que plus personne n'émet, pourtant publiée | #2180 lot 2, V194, !1053 |
| 30/10 | L-16 | La règle de publication est formulée **« un critère, trois écrivains »** : la visibilité répond seule à « ce lieu accueille-t-il du public », et la seule question est qui répond — la machine pour les lignes externes, un humain dans la Coop, un humain dans MIN | Il n'existe pas de notion d'éligibilité distincte du consentement. Corollaire : un `NULL` n'est pas « pas encore arbitré » mais « l'écrivain désigné ne s'est jamais exprimé » — un défaut de cohérence, pas une décision en attente | #2208, !1052 |
| 30/10 | — | Décision produit : on **publie par défaut**, sauf demande explicite de non-publication, et on **ne bascule pas** le stock non arbitré d'un coup | Ce stock contient des doublons : les publier ensemble les ferait tous apparaître sur la carte. Le dédoublonnage est le préalable | PO, 29 et 30/10 |
| 29/10 | L-15 | Les identifiants mednum composites portant un segment Coop sont **normalisés** (1 747 lieux) | Depuis la bascule sur le fichier national hors Coop, le registre gardait des identifiants que le fichier n'apporte plus : ces lieux ne tenaient que par la mémoire d'appariement, dont une ligne retirée suffisait à créer un doublon | #2180 lot 1, V193, !1051 |
| 29/10 | L-05, L-07 | La publication d'un lieu ne dépend **plus de l'identifiant mednum** : `visible = true` et non supprimé suffisent. `api.carto.id` devient l'identifiant du registre, l'identifiant mednum est servi à part | L'identifiant portait deux rôles incompatibles : identité publique du lieu **et** condition de son affichage. Un lieu créé dans MIN ou tout juste déclaré dans la Coop n'existait pas publiquement avant un aller-retour par le fichier national | ADR-003, #2166, V192, !1047 |
| 27/10 | L-08 | Le délai d'apparition d'une modification sur la carte passe de **~5 h à une dizaine de minutes** | La copie du site n'a pas de TTL : elle est désormais invalidée dès qu'un lieu a été modifié dans MIN ou dans la Coop, avec un tick de 10 min et 5 min minimum entre deux resets | #2027 |
| 26/10 | L-07 | L'opendata applique la **même règle que la carte**. La disjonction précédente publiait un lieu dès qu'il portait un identifiant mednum, quelle que soit sa visibilité | Des lieux masqués par leur médiateur fuyaient en données ouvertes | V187 |
| 21/10 | P-02 | Un **ex-conseiller numérique est masqué** de la carte tant qu'il n'a pas confirmé qu'il exerce encore après sa rupture de contrat | La rupture, reçue de façon asynchrone, ne retirait personne : l'emploi déclaré dans la Coop suffisait. Même règle côté Coop, qui pose la question à la connexion | #2126, V186 |
| 15/10 | L-01 | **Le registre fait foi**, la Coop comprise. Le filet quotidien qui le réalignait sur la table coop est supprimé, remplacé par une vérification en lecture seule qui signale sans corriger | La Coop écrit désormais double, dans sa table et dans le registre, dans la même transaction. Un filet correcteur aurait défait les corrections faites dans MIN | ADR-002, #2102, #2101 |
| 22/09 | P-02 | Un critère « personne portant une marque de suppression » a été ajouté à la visibilité carte, puis **annulé le jour même** | La marque est posée par une seule source (Aidants Connect, au retrait d'une habilitation) et n'est jamais effacée si la personne exerce ailleurs. Les 154 personnes que le critère retirait étaient **toutes en poste**, et 408 lieux se retrouvaient sans aucun médiateur affiché | V170 puis V171 |
| Septembre | — | Rédaction initiale des documents, à la clôture du chantier de refonte du référentiel des lieux | | #1724 |

## Reliquats

Les reliquats connus du chantier #1724 vivent dans le ticket **#1943**.

L'assertion **L-15** est fausse en production depuis le 02/11/2026 : le flux
réécrit les identifiants composites que V193 avait normalisés, dès lors que le
fichier national les réémet. La reformulation dépend d'un arbitrage — assumer
l'identifiant composite, ou normaliser à l'ingestion — et fait l'objet d'un
ticket dédié.
