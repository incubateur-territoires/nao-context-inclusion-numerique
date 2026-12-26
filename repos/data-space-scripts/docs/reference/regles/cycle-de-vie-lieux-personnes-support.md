# Lieux et médiateurs : comprendre ce qui s'affiche (et ce qui ne s'affiche pas)

*Guide à destination du support — version sans jargon technique.*

> **À quoi sert ce document.** Quand un utilisateur signale « mon lieu n'apparaît
> pas sur la carte », « ce médiateur ne devrait plus être là » ou « ma
> modification n'est pas prise en compte », ce guide explique d'où viennent les
> données, à quel rythme elles circulent, et quelles sont les raisons possibles
> d'une apparition ou d'une disparition. Les questions les plus fréquentes sont
> traitées à la fin, avec une liste de vérifications.
>
> La version technique détaillée (pour les développeurs) est dans
> [`cycle-de-vie-lieux-personnes.md`](cycle-de-vie-lieux-personnes.md).

---

## 1. Le décor : qui parle à qui

Quatre grandes briques manipulent les lieux d'inclusion numérique et les
professionnels (médiateurs, conseillers numériques, aidants) :

- **La Coop numérique** : l'outil de travail quotidien des médiateurs. C'est là
  qu'ils décrivent leurs lieux d'activité et leur profil.
- **La carte nationale** (cartographie de l'inclusion numérique) : le site grand
  public où les lieux et les médiateurs sont affichés.
- **MIN** (Mon Inclusion Numérique) : l'outil des gestionnaires (préfectures,
  collectivités…) pour piloter le déploiement sur leur territoire.
- **L'entrepôt de données** : le socle de données commun, invisible du public,
  où toutes ces informations sont rassemblées. La carte, MIN et les statistiques
  lisent tous dans l'entrepôt.

À cela s'ajoutent deux sources externes qui alimentent l'entrepôt :

- les **données Conseiller numérique** (contrats, postes, employeurs) ;
- les **données Aidants Connect** (aidants habilités et leurs structures).

**L'idée clé** : chaque outil ne « possède » pas ses propres données dans son
coin. Tout converge vers l'entrepôt, et chaque écran (carte, MIN,
statistiques) est une **fenêtre** sur l'entrepôt — chacune avec ses
propres règles d'affichage. C'est pourquoi une même personne peut être visible
dans un outil et pas dans un autre : ce ne sont pas les données qui diffèrent,
ce sont les règles de la fenêtre.

### Quelques ordres de grandeur (septembre 2026)

- **~24 300 lieux** connus de l'entrepôt : ~11 500 viennent du seul fichier
  national, ~7 800 sont connus des deux côtés (Coop + fichier national),
  ~5 000 n'existent que dans la Coop.
- **19 306 lieux affichés sur la carte** (mesure de production du 29 octobre
  2026). Jusque-là, un lieu connu de la seule Coop ne pouvait pas s'afficher
  avant d'avoir été rapproché du fichier national : ils étaient **18 595**. Ce
  n'est plus le cas (cf. § 4), et **711 lieux** de la Coop, visibles mais jamais
  référencés par le fichier national, sont arrivés sur la carte. Les lieux « Coop seulement »
  restés absents sont, pour l'essentiel, **masqués par le choix de leur
  médiateur** ou **sans réglage du tout** (leur interrupteur de partage n'a jamais
  été posé, ce qui se lit comme un refus — cf. § 4).
- **~17 000 personnes** connues de l'entrepôt, dont ~3 800 avec un compte Coop.
  **~2 300 médiateurs sont affichés sur la carte**, répartis sur ~8 300 lieux —
  un peu moins de la moitié des lieux de la carte affichent donc au moins un
  médiateur.

## 2. Première règle d'or : rien n'est jamais vraiment effacé (sauf fusion)

Quand un lieu ou une personne « disparaît » d'un écran, la fiche existe presque
toujours encore dans l'entrepôt. Elle est simplement **marquée**
(supprimée, masquée, inactive…) et la fenêtre concernée choisit de ne plus la
montrer.

**La seule vraie exception : les fusions de doublons.** Quand deux fiches
décrivent le même lieu (ou la même personne) et sont fusionnées, la fiche en
double est **réellement supprimée** — mais pas perdue : tout ce qu'elle portait
(activités, rattachements, informations) a d'abord été reversé dans la fiche
conservée, et l'opération laisse une trace consultable par l'équipe data.

Conséquence pratique pour le support : face à une disparition, la bonne question
n'est pas « où sont passées les données ? » mais « **quelle règle d'affichage la
fiche ne remplit-elle plus ?** ». Et face à une présence indésirable : « quelle
règle continue-t-elle de remplir ? ».

## 3. Deuxième règle d'or : les délais de mise à jour

Toutes les informations ne circulent pas à la même vitesse :

| Ce qui change | Délai pour le voir ailleurs |
|---|---|
| Un médiateur modifie son lieu dans la Coop | **immédiat** dans l'entrepôt ; sur la carte : **une dizaine de minutes** |
| Un gestionnaire modifie un lieu dans MIN *(lieux du fichier national, et lieux Coop dès leur ouverture dans MIN)* | **immédiat** dans l'entrepôt et MIN ; sur la carte : **une dizaine de minutes** ; dans la Coop : le médiateur est prévenu de l'écart à sa prochaine ouverture du lieu |
| Le fichier national des lieux (partenaires hors Coop) | **chaque nuit** |
| Les données Aidants Connect | **chaque matin** |
| Les données Conseiller numérique (contrats, postes) | **toutes les deux semaines** environ |
| Le nombre de médiateurs d'un lieu dans les statistiques | **immédiat** (calculé à la consultation depuis le 15 octobre 2026 ; auparavant recopié chaque matin) |
| Contrôles automatiques (ils signalent, ne corrigent rien) | **chaque matin** |

**Cas particulier de la carte nationale** : le site de la carte garde sa propre
copie des données. Depuis octobre 2026, un contrôle automatique tourne **toutes
les dix minutes** : dès qu'un lieu a été modifié dans MIN ou dans la Coop, il
demande à la carte de rafraîchir sa copie. Une modification (y compris un
masquage ou une suppression) met donc **une dizaine de minutes** à s'afficher.
Les rafraîchissements restent espacés d'au moins cinq minutes : si l'un vient
d'avoir lieu, la modification part au contrôle suivant. Avant cette
amélioration, le délai pouvait atteindre cinq heures ; un document ou une
consigne qui parle encore de « ~5 h » est périmé.

Réflexe support : avant d'ouvrir un signalement, vérifier si le délai normal est
simplement encore en cours. Une modification faite dans la Coop ou dans MIN se
voit vite partout, la carte comprise ; en revanche une fin de contrat de
conseiller numérique peut mettre **jusqu'à deux semaines** à arriver dans
l'entrepôt.

## 4. Les lieux d'inclusion

### D'où viennent-ils ?

Un lieu peut entrer dans l'entrepôt par trois portes :

1. **La Coop** : un médiateur déclare son lieu d'activité. C'est la source la
   plus vivante.
2. **Le fichier national** de la cartographie : des lieux transmis par d'autres
   réseaux et partenaires (France Services, associations, collectivités…),
   rechargé chaque nuit.
3. **MIN** : les gestionnaires corrigent les fiches des lieux (informations,
   affichage sur la carte, suppression), chacun sur son périmètre (cf. § 6,
   « Qui peut éditer quoi »). Depuis le 15 octobre 2026, l'entrepôt accepte
   aussi les corrections faites dans MIN sur les lieux **déclarés dans la
   Coop** : la Coop a confirmé que la fiche de l'entrepôt fait foi. L'ouverture
   de ces lieux à la modification dans MIN est en cours ; jusque-là, ils y
   restent en lecture seule, avec un message qui renvoie vers la Coop.

Un même lieu réel peut être connu de plusieurs sources à la fois. Dans ce cas,
un travail de rapprochement (en partie automatique, en partie validé par un
humain) relie les fiches pour n'en montrer qu'une.

### Qui a « raison » quand deux sources disent des choses différentes ?

Cinq principes simples :

- **La fiche de l'entrepôt fait foi**, pour tous les outils, la Coop comprise
  (confirmé par l'équipe Coop le 15 octobre 2026). Quand un gestionnaire
  corrige un lieu dans MIN, sa correction a raison : aucun traitement
  automatique ne la défait. La Coop écrit elle-même chacune de ses
  modifications dans la fiche de l'entrepôt ; plus aucun traitement ne le
  fait à sa place. Chaque matin, une **vérification automatique** s'assure
  seulement que chaque lieu de la Coop a bien sa fiche dans l'entrepôt, et
  qu'aucune fiche ne renvoie à un lieu que la Coop a fait disparaître. Elle
  ne corrige rien : si l'un de ces cas se présente, l'équipe data est
  alertée et l'instruit avec la Coop.

- **L'information la plus récente gagne** — à condition que la date de mise à
  jour corresponde à un vrai changement.
- **Celui qui sait a raison** : une information renseignée ne se fait jamais
  écraser par un « vide ». Si une source ne connaît pas le téléphone d'un lieu,
  elle ne peut pas effacer le téléphone connu par une autre.
  *Pourquoi cette règle ?* Elle protège contre les **flux automatiques** : un
  fichier importé chaque nuit avec une colonne vide effacerait sinon des
  milliers de téléphones d'un coup. Elle ne s'applique qu'aux automates : un
  **humain** qui efface volontairement une information est respecté (il retire
  sa contribution), et si une valeur venue d'ailleurs subsiste, l'écran de
  comparaison la lui re-propose pour qu'il tranche. Le revers assumé : une
  vieille valeur fausse venue d'une autre source peut persister jusqu'à ce
  qu'un humain la corrige — c'est le prix pour ne jamais perdre de donnée en
  silence.
  ⚠️ **Limite connue sur les lieux** (constatée le 30 octobre 2026, non
  corrigée) : le rechargement nocturne du fichier national ne compare pas les
  informations une par une. Il regarde **une seule date** par fiche ; si le
  fichier est plus récent, il réécrit **tout le bloc d'informations du lieu**
  d'un coup — donc une information absente du fichier efface bien celle qu'on
  connaissait. Seule l'adresse est protégée. Si un lieu « perd » son téléphone
  ou ses horaires le lendemain d'un import, c'est cette limite : le signaler à
  l'équipe data.
- **En cas de vrai désaccord, c'est un humain qui tranche** : quand la fiche
  Coop et la fiche de l'entrepôt divergent (par exemple après une correction
  faite dans MIN), le médiateur qui ouvre son lieu dans la Coop est prévenu
  par un écran de comparaison et choisit quoi garder. Rien n'est arbitré en
  douce dans son dos. S'il enregistre sa propre version, c'est elle qui
  devient la fiche de l'entrepôt — y compris, si le lieu avait été supprimé
  dans MIN, en le faisant revenir : la Coop considère qu'un médiateur qui met
  à jour son lieu prouve qu'il existe.
- **Ce qu'on sait d'un lieu n'est pas ce qu'on a décidé pour lui.** Ce qu'on
  sait (adresse, horaires, services, téléphone…) suit les règles ci-dessus :
  l'information la plus récente l'emporte, et aucune source n'a le dernier mot
  par principe — ni le fichier national, ni la Coop, ni MIN. Ce qu'on a décidé
  (le lieu est-il affiché sur la carte ? est-il supprimé ?) n'appartient qu'aux
  personnes qui gèrent le lieu, depuis la Coop ou depuis MIN. Le fichier
  national est un flux automatique : il ne peut ni masquer ni ré-afficher un
  lieu qu'un humain a géré. Un lieu masqué ou supprimé par un gestionnaire
  reste masqué, même si le fichier national continue de le lister chaque nuit.

### Pourquoi un lieu s'affiche — ou pas — sur la carte

Depuis le 27 octobre 2026, un lieu apparaît sur la carte nationale s'il remplit
**deux conditions**, et deux seulement :

1. il est **marqué comme visible**. Qui pose cette marque dépend de qui gère le
   lieu : le médiateur dans la Coop pour un lieu de la Coop, le gestionnaire
   dans MIN pour un lieu qu'il a repris, et — pour un lieu du fichier national
   que personne n'a jamais géré — sa simple présence au fichier (présent =
   affiché, disparu du fichier = retiré) ;
2. il n'a pas été **supprimé**.

**Ce qui a changé** : jusque-là, il fallait en plus que le lieu ait été
**référencé** par le fichier national (rapprochement automatique ou validé à la
main). Un lieu créé dans MIN, ou tout juste déclaré dans la Coop, n'existait donc
pas publiquement avant d'avoir fait l'aller-retour par le fichier national. Ce
n'est plus une condition : un lieu visible s'affiche tout de suite, et son
identifiant national lui arrive plus tard s'il est un jour décrit par le fichier.

⚠️ **Le troisième cas : « personne n'a réglé l'affichage ».** Le réglage d'un
lieu peut valoir **oui**, **non**, ou **rien du tout**. Dans ce dernier cas, le
lieu **n'est pas affiché**, et ce silence **se lit comme un refus**.

Qui aurait dû répondre dépend du lieu : la **machine** pour un lieu décrit par le
fichier national, le **médiateur** dans la Coop, le **gestionnaire** dans MIN
(§ 1.3 du document de référence). Un réglage absent veut donc dire que
l'interlocuteur attendu ne s'est jamais exprimé — ce n'est pas un choix du
produit, c'est un trou à combler.

Le PO a tranché : on **publie par défaut**, sauf demande explicite de
non-publication, et on **ne bascule pas** le stock existant d'un coup, parce
qu'il contient des doublons.

Pour un utilisateur qui demande « pourquoi mon lieu n'est pas affiché alors que
je ne l'ai pas masqué ? », la réponse est donc : personne n'a encore réglé
l'affichage de ce lieu — c'est à faire dans la Coop par le médiateur, ou dans MIN
par le gestionnaire.

La **publication par la Coop** reste une notion utile, mais elle ne commande plus
l'affichage sur la carte : elle décide de ce que la Coop transmet au **fichier
national** (depuis le 28 octobre 2026 : un lieu visible, dont l'adresse est
reconnue par la Base Adresse Nationale, et qui déclare au moins un service — la
condition « au moins un médiateur exerce encore » a été retirée). Un lieu Coop non publié de cette façon peut
donc être sur la carte sans être connu du fichier national.

Points importants :

- Un lieu **masqué** par son médiateur (Coop) ou par un gestionnaire (MIN)
  garde sa fiche et son identifiant national : rendu à nouveau visible, il
  revient tel quel.
- Le fichier national ne peut **ni faire disparaître ni faire réapparaître** un
  lieu géré dans la Coop ou dans MIN : pour ces lieux, seuls ces outils
  commandent.
- **Un lieu créé dans MIN sans adresse reconnue** par la Base Adresse Nationale
  est créé **masqué**, même si son auteur a demandé l'affichage — MIN le lui
  signale. C'est une règle reprise de la Coop : sans adresse localisable, le
  lieu ne pourrait pas être placé sur la carte. Pour l'afficher, corriger
  d'abord l'adresse.
- **Un lieu supprimé dans MIN est retiré de la carte** sans attendre : la
  suppression coupe aussi l'affichage, elle ne se contente pas de marquer la
  fiche.
- Les **données ouvertes** (data.gouv) suivent exactement la même règle que la
  carte depuis le 26 octobre 2026. La petite série de lieux masqués qui y
  apparaissait encore est **corrigée**.
- Un lieu porte le **logo Conseiller numérique** (et ressort dans le filtre
  « Dispositifs > Conseillers numériques ») dès qu'au moins un **conseiller
  numérique en poste** y est affiché. Ce logo avait disparu de toute la carte
  fin octobre 2026 ; il est rétabli depuis le 3 novembre. Il ne s'affiche pas
  encore dans MIN.

## 5. Les personnes (médiateurs, conseillers numériques, aidants)

### D'où viennent-elles ?

Une même personne peut être connue par plusieurs canaux, qui se complètent :

- **la Coop** : son compte et son profil de médiateur ;
- **le dispositif Conseiller numérique** : son poste, son contrat, son employeur ;
- **Aidants Connect** : son habilitation d'aidant et sa structure.

L'entrepôt **rapproche** ces canaux pour reconstituer une seule fiche par
personne (par exemple, reconnaître que tel conseiller numérique et tel compte
Coop sont la même personne). Ce rapprochement est prudent : en cas de doute, on
ne fusionne pas.

### La notion d'« activité » : trois compteurs qui ne disent pas la même chose

C'est la principale source de confusion. Trois choses différentes coexistent :

1. **Avoir un emploi actif** chez une structure (selon la source : contrat
   Conseiller numérique en cours, habilitation Aidants Connect active, ou
   rattachement déclaré dans la Coop) ;
2. **Exercer dans un lieu** : la personne s'est déclarée en activité sur ce lieu
   dans la Coop, sans date de fin ;
3. **Avoir un contrat Conseiller numérique en cours** (non rompu).

Ces trois informations ne se mettent pas à jour automatiquement l'une l'autre.
Exemple concret et fréquent : **un conseiller numérique dont le contrat est
rompu peut rester rattaché à sa structure dans la Coop** tant que ni lui ni sa
structure n'a mis à jour sa situation. Depuis octobre 2026, la carte ne s'en
contente plus : dès que la fin de contrat est connue, la personne est retirée
de la carte jusqu'à ce qu'elle confirme dans la Coop qu'elle exerce encore
(cf. condition 5 ci-dessous).

### Pourquoi une personne s'affiche — ou pas — sur la carte

Pour qu'un médiateur apparaisse sur la carte, **cinq conditions** doivent
être réunies **en même temps** :

1. il exerce actuellement dans **au moins un lieu** déclaré dans la Coop (et ce
   lieu est lui-même visible, cf. § 4) ;
2. son **compte Coop existe** toujours (non supprimé) ;
3. il n'a pas choisi d'être **masqué** (option de confidentialité dans la Coop) ;
4. sa situation d'emploi l'y autorise (un conseiller numérique, même ancien,
   doit avoir un emploi actif ; un aidant Aidants Connect est admis d'office ;
   un médiateur « autre » est admis sur sa seule déclaration) ;
5. si son contrat a été **rompu** et qu'il n'a plus de contrat en cours, il a
   **confirmé dans la Coop qu'il exerce encore** depuis cette rupture. Tant
   qu'il ne l'a pas fait, la Coop lui affiche un écran qui lui pose la question
   à chaque connexion, et la carte ne l'affiche pas. Un choix fait le jour même
   de la rupture compte. Au lancement (octobre 2026), environ 380 personnes
   étaient dans ce cas.

La mention **« Conseiller Numerique »** affichée à côté d'un médiateur est
réservée aux conseillers **actuellement en poste** dans le dispositif (contrat
non rompu). Un ancien conseiller qui exerce toujours apparaît comme
« Médiateur numérique » (ou « Aidant Connect » s'il est aidant habilité).
Jusqu'au 3 novembre 2026, il gardait à tort la mention « Conseiller
Numerique » : environ 120 personnes étaient concernées.

⚠️ Ce qui **ne compte pas** : le fait qu'une fiche porte une marque de
suppression dans l'entrepôt. Cette marque est un **héritage** : les anciens
imports d'Aidants Connect (jusqu'en février 2026) et de la Coop la posaient, et
elle n'a jamais été effacée quand la personne continuait d'exercer par ailleurs.
Aujourd'hui, retirer une habilitation Aidants Connect désactive seulement le
lien avec la structure. Une conseillère
numérique en poste peut donc porter une marque de suppression datant de 2022 :
elle reste, à juste titre, sur la carte. Un essai d'ajout de cette condition le
22/09/2026 a été annulé le jour même, après avoir constaté que les 154 personnes
qu'il retirait étaient toutes en poste.

La **recherche par nom** de la barre de recherche de la carte applique
exactement les mêmes conditions : un médiateur n'y est trouvable que dans les
lieux où sa fiche s'affiche. Jusqu'au 14 décembre 2026, elle s'appuyait sur une
ancienne copie du choix de confidentialité, figée depuis août 2026 : environ
70 médiateurs qui avaient choisi d'être masqués dans la Coop restaient
trouvables par leur nom, et une centaine d'autres l'étaient encore dans des
lieux qu'ils avaient quittés.

Autrement dit : **la carte n'affiche que des personnes ayant un compte Coop.**
C'est structurel : la carte affiche les médiateurs *via* leurs lieux d'activité
déclarés dans la Coop, il n'y a pas d'autre chemin. Une personne sans compte
Coop — même conseiller numérique en poste ou aidant habilité Aidants Connect —
n'apparaît jamais sur la carte.

À l'inverse, dans **MIN**, les gestionnaires voient les professionnels de leur
territoire dès qu'ils ont un **emploi actif** connu (Coop, Conseiller numérique
ou Aidants Connect) — pas besoin de lieu. Un filtre « anciens » permet d'y
retrouver les sortants. C'est pourquoi il est normal de voir dans MIN des
personnes absentes de la carte, et réciproquement.

### Pourquoi une personne « disparue » traîne encore quelque part

- **Personne ne supprime les fiches** : si quelqu'un quitte le dispositif, sa
  fiche reste, marquée inactive au mieux. Si la source d'origine (export
  Conseiller numérique, Aidants Connect) cesse simplement de la mentionner, la
  fiche reste **en l'état, sans être désactivée** — sa disparition amont est
  silencieuse. Exception depuis octobre 2026 : quand une personne disparaît de
  l'export Conseiller numérique, ou y change de structure, son ancien
  rattachement est bien désactivé. Pour éviter qu'un fichier incomplet ne
  désactive tout le monde, l'import s'arrête avant de rien modifier si le
  fichier reçu est nettement plus petit que ce qui est déjà en base.

### Les coordonnées (nom, email, téléphone) : qui voit quoi, et d'où ça vient

Les coordonnées d'une personne peuvent venir de plusieurs endroits : son
**compte Coop** (la source vivante — c'est elle qui fait foi), et son **dossier
Conseiller numérique** (mails pro et perso déclarés à l'époque du recrutement).

- **Sur la carte nationale** : si le médiateur est visible (cf. plus haut), sa
  fiche affiche son nom et son email **lus en direct sur son compte
  Coop** (à défaut, l'email professionnel du dossier Conseiller numérique).
  **Son numéro de téléphone n'est plus jamais affiché** (depuis le
  10 décembre 2026) : ce numéro venait de ProConnect et était souvent un
  numéro personnel. Seul le téléphone d'accueil du lieu reste visible.
  Conséquence : pour corriger un email affiché sur la carte, il suffit de
  **modifier son compte Coop** — le changement apparaît au prochain
  rafraîchissement de la carte (une dizaine de minutes). Et une personne masquée n'a **aucune**
  coordonnée exposée.

  Depuis septembre 2026, seules les **adresses professionnelles** entrent dans
  ce calcul : l'adresse personnelle déclarée à l'époque du recrutement n'est
  plus utilisée pour alimenter la carte. Attention toutefois : si la même
  adresse a été saisie **aussi** comme adresse du compte Coop, c'est cette
  dernière qui s'affiche — la règle porte sur la provenance de l'adresse, pas
  sur son contenu. Une personne qui ne veut pas voir telle adresse publiée doit
  la changer sur son compte Coop.
- **Dans MIN** : les gestionnaires (accès restreint) voient davantage —
  notamment les mails du dossier Conseiller numérique. ⚠️ Une partie de ces
  coordonnées provient de **copies plus anciennes** : il est possible qu'un
  email soit périmé dans MIN alors que la carte affiche le bon. Dans ce cas, ce
  n'est pas la personne qui s'est trompée — le signaler à l'équipe data.
- **En données ouvertes (data.gouv)** : **jamais aucune coordonnée
  personnelle**. Seuls les contacts *des lieux* (téléphone d'accueil, email de
  la structure, site web) sont publiés — ce sont des données professionnelles
  publiques, à ne pas confondre avec celles des personnes.

## 6. Les questions fréquentes, avec la liste de vérifications

### Réflexe n° 0, avant toute vérification : qui gère ce lieu ?

Le premier tri à faire est toujours : **le lieu est-il géré par la Coop, ou
vient-il du fichier national ?** Les règles (et les solutions) diffèrent.

- **Où regarder** : sur la fiche du lieu (carte), le champ « source ».
  « Coop numérique » = géré par la Coop. La présence de médiateurs rattachés
  sur la fiche est aussi un bon indice « Coop ».
- ⚠️ **Limite à connaître** : la « source » affichée est celle du **dernier
  outil qui a écrit** sur la fiche, pas de son origine. Un lieu géré par la
  Coop mais jamais ré-édité récemment peut encore afficher une autre source.
  En cas de doute, l'équipe data tranche en quelques secondes.
- **Qui peut éditer quoi** :
  - lieu **géré par la Coop** → son médiateur, dans la Coop ; et, dès son
    ouverture dans MIN (en cours, octobre 2026), les gestionnaires selon leur
    rôle (tableau ci-dessous). Une correction faite dans MIN fait foi ; le
    médiateur en est prévenu dans la Coop et peut la reprendre ;
  - lieu du **fichier national** (sans médiateur Coop) → les gestionnaires,
    dans MIN, selon leur rôle (tableau ci-dessous) ; sinon il ne bouge qu'avec
    le rechargement nocturne du fichier national. Et si un médiateur de la
    Coop déclare son activité sur ce lieu, la Coop l'« adopte » et il devient
    un lieu géré par la Coop.

**Qui peut modifier un lieu dans MIN** (octobre 2026) :

| Profil | Lieux modifiables |
|---|---|
| Administrateur | tous |
| Gestionnaire de région | les lieux de sa région |
| Gestionnaire de département (préfecture) | les lieux de son département |
| Structure **co-porteuse** de la gouvernance d'un département (souvent le conseil départemental) | les lieux de ce département, comme le gestionnaire de département, plus les lieux de sa structure |
| Structure **simplement membre** d'une gouvernance | seulement les lieux de sa structure, comme une structure hors gouvernance |
| Gestionnaire de structure | les lieux de sa structure : là où exerce un de ses salariés, ou là où un médiateur a exercé pendant son emploi chez elle |

Un gestionnaire peut modifier exactement les lieux de sa liste « Suivi des
lieux » (les lieux gérés par la Coop, tant que leur ouverture dans MIN n'est
pas faite, exceptés) : les deux suivent la même règle.

Ce que tous peuvent modifier : la description, les informations pratiques,
les services et types d'accompagnement, les modalités d'accès, les publics
accueillis. Ce qui reste réservé aux **testeurs** (ouverture progressive) :
les informations générales, la suppression et l'affichage sur la carte.

### « Mon lieu n'apparaît pas sur la carte »

🎥 Tuto vidéo : [mettre à jour les informations et la visibilité de mon lieu](https://www.loom.com/share/4dc29c9ffd0d40dab4558b4670fed3c8)

1. **Qui gère le lieu ?** (réflexe n° 0 ci-dessus — s'il vient du fichier
   national, les points suivants ne s'appliquent pas)
2. Le lieu est-il **visible** dans les réglages de la Coop ? (choix du médiateur)
3. Ou bien **personne ne s'est-il jamais prononcé** sur son affichage ? C'est le
   cas le plus courant pour un lieu ancien jamais rouvert : sans réponse, le
   lieu n'est pas affiché (cf. § 4). Le régler dans la Coop ou dans MIN suffit.
   ⚠️ Ne plus répondre « il n'est pas encore référencé pour la cartographie » :
   depuis le 27 octobre 2026, le référencement n'est plus une condition.
4. Le lieu a-t-il été **supprimé** puis recréé récemment ?
5. Le lieu a-t-il été **masqué ou supprimé dans MIN** par un gestionnaire ?
   (le fichier national ne le rallume plus : c'est voulu, cf. § 4)
6. Le lieu a-t-il été **créé dans MIN avec une adresse que la Base Adresse
   Nationale ne reconnaît pas** ? Il est alors masqué d'office (cf. § 4) :
   corriger l'adresse, puis régler l'affichage.
7. La modification date-t-elle de **moins d'une dizaine de minutes** ? (cycle de
   rafraîchissement de la carte, cf. § 3 — délai normal)

### « Ce lieu est sur la carte alors qu'aucun médiateur n'y est affiché »

Ce n'est pas une anomalie : c'est le régime normal depuis le 29 octobre 2026, et
c'est le cas de la très grande majorité des lieux arrivés ce jour-là.

Ce qui a changé, en trois temps :

1. **Avant**, un lieu de la Coop n'apparaissait sur la carte que s'il avait été
   repris par le fichier national. Or la Coop ne transmettait au fichier national
   que les lieux **où un médiateur exerçait encore**. Un lieu sans médiateur
   n'était donc jamais transmis, jamais référencé, jamais affiché.
2. **Le 28 octobre**, la Coop a retiré cette condition : elle transmet désormais
   tous ses lieux visibles.
3. **Le 29 octobre**, le référencement a cessé d'être une condition d'affichage
   chez nous. Un lieu de la Coop s'affiche sur le seul choix de partage de son
   équipe.

Résultat : un lieu partagé s'affiche **même si personne n'y est déclaré en
activité**, et c'est le cas de la quasi-totalité des 711 lieux arrivés le
29 octobre. Un lieu d'accueil peut être bien réel sans qu'un professionnel y soit
rattaché dans la Coop.

Rien à corriger, donc. Si un gestionnaire estime qu'un lieu précis ne devrait pas
être public, la réponse est le réglage d'affichage — dans la Coop par le
médiateur, dans MIN par le gestionnaire — et non le rattachement d'un médiateur.

### « Je ne peux pas modifier ce lieu dans MIN »

1. **Qui gère le lieu ?** (réflexe n° 0) S'il est géré par la Coop et que
   leur ouverture dans MIN n'est pas encore faite, il se modifie dans la
   Coop : la lecture seule dans MIN est alors normale, et temporaire.
2. Le lieu apparaît-il dans la liste **« Suivi des lieux »** de
   l'utilisateur ? Un lieu absent de sa liste n'est pas modifiable par lui ;
   pour un gestionnaire de département ou de région, le lieu doit être dans
   son département ou sa région.
3. Pour un conseil départemental ou une autre structure : est-elle
   **co-porteuse** de la gouvernance du département ? Le vérifier dans MIN,
   page « Membres » de la gouvernance (rôle « Co-porteur »). Simplement membre,
   elle ne peut modifier que les lieux de sa structure.
4. Le bloc concerné est-il les **informations générales**, la suppression ou
   l'affichage sur la carte ? Ces trois actions sont encore réservées aux
   testeurs.

### « Je ne vois plus tous les lieux d'un département dans « Suivi des lieux » »

Depuis octobre 2026 (SEPT #2092), une structure ne voit tous les lieux d'un
département que si elle est **co-porteuse** de sa gouvernance. Simplement
membre, elle ne voit plus que les lieux de sa structure, comme une structure
hors gouvernance. C'est voulu.

1. Vérifier le rôle de la structure dans la gouvernance (page « Membres »,
   rôle « Co-porteur »).
2. Le tableau de bord du département peut encore afficher des points de
   vigilance sur des lieux absents de la liste : écart connu, en cours
   d'arbitrage.

### « J'ai corrigé un lieu Coop dans MIN et le médiateur voit autre chose » / « Un lieu supprimé dans MIN est revenu »

1. La correction faite dans MIN **fait foi** : c'est elle que lisent la carte,
   les données ouvertes et la Coop elle-même. Aucun traitement automatique ne
   la défait.
2. Le médiateur, lui, est **prévenu de l'écart** quand il ouvre son lieu dans
   la Coop, et choisit quoi garder. S'il enregistre sa version, elle devient
   la fiche de référence : c'est voulu, l'humain tranche.
3. Un lieu **supprimé dans MIN** peut revenir si un médiateur le met à jour
   dans la Coop : la Coop considère qu'un lieu qu'on met à jour existe. Voir
   avec le médiateur avant de supprimer à nouveau.

### « Ce médiateur ne devrait plus apparaître sur la carte »

1. A-t-il encore une **activité en cours sur un lieu** dans la Coop ? (c'est le
   cas le plus fréquent : la structure n'a pas clôturé son rattachement)
2. S'il s'agit d'un conseiller numérique en fin de contrat : la fin de contrat
   met **jusqu'à deux semaines** à arriver. Une fois connue, la personne
   disparaît de la carte jusqu'à ce qu'elle confirme dans la Coop qu'elle
   exerce encore (cf. § 5, condition 5). Si elle reste affichée, c'est qu'elle
   l'a confirmé après la rupture.
3. La personne peut se **masquer elle-même** dans la Coop (option de
   confidentialité) : c'est la solution immédiate à proposer.

### « Cette personne n'apparaît pas sur la carte alors qu'elle est en poste »

1. A-t-elle un **compte Coop** avec un **lieu d'activité déclaré** ? Sans cela,
   elle ne peut pas apparaître, quel que soit son statut.
2. Son lieu est-il lui-même visible sur la carte ?
3. A-t-elle activé l'option « ne pas être visible » ?
4. Conseiller numérique : son emploi actif est-il bien connu ? (délai de
   deux semaines possible)
5. Son contrat a-t-il été rompu récemment ? Elle doit alors répondre, à sa
   prochaine connexion à la Coop, à la question « exercez-vous encore ? » ;
   elle réapparaît dès qu'elle répond oui (au plus tard au rafraîchissement
   suivant de la carte).

### « Un lien que j'avais enregistré vers un lieu ne fonctionne plus »

Depuis le 29 octobre 2026, l'adresse officielle d'une fiche de lieu sur la carte
repose sur **notre** identifiant de fiche, qui ne bouge plus, et non plus sur
l'identifiant venu du fichier national, qui changeait à chaque fusion en amont.
Le site de la carte garde les anciennes adresses vivantes en conservant les deux
clefs — sauf pour deux populations dont l'ancien identifiant a été nettoyé :
environ **1 750 lieux** dont il mêlait un code Coop et un code partenaire,
nettoyés le même jour pour que le rapprochement avec le fichier national
refonctionne, et environ **6 240 lieux connus de la seule Coop** (30 octobre
2026), dont l'identifiant national a été retiré faute de correspondance — le
fichier national ne décrit pas ces lieux.

Pour ces lieux, un lien enregistré de longue date peut donc ne plus aboutir.
Ce qu'il faut répondre : la fiche existe toujours, seule son adresse a changé —
la retrouver par la recherche de la carte, puis remplacer le lien. L'équipe data
conserve la correspondance ancien / nouvel identifiant si un partenaire a
beaucoup de liens à reprendre.

### « Les chiffres de MIN et la carte ne disent pas la même chose »

C'est attendu : MIN compte les professionnels **en emploi** sur un territoire,
la carte affiche les médiateurs **présents dans un lieu visible**. Les deux
règles sont différentes par construction (cf. § 5).

### « Mes coordonnées affichées sont fausses / je veux les changer »

0. **« Mon numéro de téléphone personnel apparaît sur la carte »** : ce n'est
   plus possible depuis le 10 décembre 2026, plus aucun téléphone de médiateur
   n'est publié. Si un numéro personnel apparaît encore, c'est celui **du
   lieu** (téléphone d'accueil) : le corriger sur la fiche du lieu, dans la
   Coop ou dans MIN.
1. Sur la **carte** : corriger l'email du **compte Coop** — c'est
   la source affichée ; effet sous une dizaine de minutes. En pratique la modification passe par
   **ProConnect** (profil Coop → modifier → continuer vers ProConnect).
2. La personne ne veut plus afficher ses coordonnées du tout : option de
   confidentialité dans la Coop (elle disparaît alors entièrement de la carte).
3. Coordonnées fausses **dans MIN** uniquement : probablement une copie
   ancienne (cf. § 5) — transmettre à l'équipe data.

### « J'ai modifié une fiche et je ne vois pas le changement »

1. Où a été faite la modification (Coop, MIN) et où regarde-t-on le résultat ?
2. Les modifications Coop et MIN sont quasi immédiates dans les outils, et la
   **carte** suit en **une dizaine de minutes** ; ce qui vient des fichiers
   externes suit les délais du § 3.
3. Si deux sources se contredisent, se rappeler : le plus récent gagne, et une
   valeur renseignée ne peut pas être effacée par un vide venu d'ailleurs.

---

*Ce guide décrit ce qui s'affiche **aujourd'hui**. L'historique des règles —
ce qui a changé, quand et pourquoi — est tenu à part dans
[`cycle-de-vie-evolutions.md`](cycle-de-vie-evolutions.md).*

*En cas de doute sur un cas précis qui ne rentre dans aucune de ces cases, le
transmettre à l'équipe data avec le nom du lieu ou de la personne et l'écran
concerné : des outils internes permettent de retracer exactement quelle règle
s'applique, y compris le motif précis d'exclusion de la carte.*
