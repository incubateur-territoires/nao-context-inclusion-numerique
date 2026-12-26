# Coordination coop ↔ dataspace — lieux d'inclusion (2026-09-09)

> **Statut** : figé · **Public** : tech · **Mis à jour** : 2026-10-15 · **Tickets** : #1724, #2102

*Note de coordination du déploiement de la double écriture coop (chantier #1724),
versionnée le 15/10/2026 depuis une copie locale : interlocuteurs remplacés par
leur rôle, détail de connexion retiré. Le contenu est celui du 09/09/2026 au
soir ; les règles en vigueur sont dans
[`cycle-de-vie-lieux-personnes.md`](../../reference/regles/cycle-de-vie-lieux-personnes.md).*

## Ce que #2102 rend caduc (15/10/2026)

L'équipe Coop a confirmé le 15/10/2026 que le **registre `main.lieu_inclusion`
fait foi** : la coop double-écrit chaque modification et lit le registre ; une
mise à jour faite dans le registre a raison. MIN modifie désormais les lieux coop
au registre seul (`updated_at_min`, `source='Mon Inclusion Numérique'`,
`edited_by='min'`, jamais `updated_at_coop` ni `coop.*`). En conséquence :

- le **filet quotidien est supprimé**, avec le DAG `coop-import` : plus aucun
  traitement n'écrit le registre à la place de la coop. Ni réalignement sur
  `coop.lieu_inclusion` (miroir métier, adresses), ni inscription d'office des
  lieux coop absents, ni retrait des orphelins. Il est remplacé par une
  **vérification quotidienne en lecture seule** (`verification-coherence-lieux-coop`)
  qui signale sur Mattermost (verdict OK/NOK) un lieu coop vivant absent du
  registre ou une inscription orpheline, et ne corrige rien ;
- le **compteur `mediateurs_en_activite`** n'est plus recopié dans le registre :
  les vues qui le lisaient le calculent sur `coop.mediateurs_en_activite` (V185) ;
- la **surveillance par `main.lieu_divergences_coop`** ne vaut plus alarme : la
  vue compte désormais des écarts légitimes (corrections MIN), dont la Coop
  prévient ses médiateurs par sa modale d'écart ;
- les points d'attention « chemins hors Prisma » ci-dessous restent vrais, mais
  plus aucun batch ne rattrape un tel chemin (au mieux, la vérification signale
  un lieu créé sans inscription).

Le reste (double écriture, `source`, cycle de vie carto restreint aux lignes
non-coop, gouvernance du rôle `sonum`) est inchangé.

---

*Remplace le contrat v1 (2026-08-20) ET le brouillon v2 du matin : la coop a implémenté sa
double écriture (PR `coop-mediation-numerique#615`, draft), qui va au-delà de ce qu'on
comptait demander. Ce document devient une note de coordination pour le déploiement.*

## Ce que fait leur PR #615 (revue dataspace, 2026-09-09)

Double écriture applicative Prisma, même transaction : update par lien coop / **adoption**
d'une inscription existante sans lien (anti-doublon, matching carto_id puis `lieu-identite`)
/ insert ; colonnes écrites **par chemin** (jamais toute la ligne — préserve les valeurs
tierces) ; adresse résolue par **notre** `main.trouver_ou_creer_adresse_lieu` (V155) ;
`source = 'Coop numérique'` posé à chaque écriture ; revendication prudente du carto_id ;
suppression par `deleted_at` ; difftool de synchronisation à l'édition (= le garde-fou
« l'humain tranche », déjà construit). Leur migration Prisma est proprement gardée (inerte
en prod, modélisation seulement). **Verdict : remplace notre trigger (retiré de !984) —
c'est la bonne implémentation du « la coop le dit au référentiel ».**

## Ce que le dataspace fournit (MR !984 — ne conditionne plus leur déploiement, cf. séquencement)

1. **Grants** — ⚠️ caduc pour leur déploiement (réponse de l'équipe Coop, 2026-09-10) :
   l'app coop se connecte en `sonum`, PROPRIÉTAIRE de la table — aucun grant ne la
   contraint ni ne la débloque ; sa protection = le typage `ColonnesDuRegistre` (vérifié
   par eux sur le SQL émis). Les grants !984 restent posés comme périmètre officiel des
   colonnes coop, prêts pour une future connexion sous rôle borné. **Point de gouvernance
   ouvert** : l'app coop écrit en propriétaire — aucune protection base ne s'applique au
   vrai écrivain ; à instruire (rôle applicatif borné).
2. **Cycle de vie carto restreint aux lignes non-coop** : le déréférencement nocturne et la
   réactivation forcée n'écrivent plus les lignes coop — sinon ping-pong quotidien avec
   leur interrupteur de partage. La visibilité d'un lieu coop = le choix du médiateur.
3. **Re-matérialisation du stock** (~12 700 lignes jamais touchées par leur code) avec
   combinaison du contact : ~330 lieux gardent au registre des téléphones/courriels/sites
   issus des sources externes — leur difftool les proposera à l'édition.
4. **Vue `main.lieu_divergences_coop`** (SELECT accordé à `coop`) : divergences champ par
   champ — utilisable par leur difftool s'ils veulent, sert aussi de monitoring.

## Séquencement de déploiement (corrigé 2026-09-10)

1. La coop déploie #615 **quand elle veut** (sonum propriétaire — !984 ne la conditionne
   plus). Idéalement la restriction du cycle de vie carto (!984) est mergée avant ou peu
   après (sinon ping-pong quotidien sur le drapeau de visibilité, borné tant que la vue
   V153 ANDe avec le drapeau coop).
2. Merge !984 puis !985 (bascule) côté dataspace — dans cet ordre, indépendamment d'eux.
   Bonus si la coop déploie AVANT la bascule : la fenêtre de gel métier disparaît (leurs
   écritures maintiennent le registre frais).
3. Surveillance : `main.lieu_divergences_coop` (divergences hors contacts comblés = à
   investiguer — NB : la coop ne l'utilise pas, son difftool recalcule ; la vue reste pour
   MIN et le monitoring) + filet quotidien (lieux sans inscription = chemin raté).
   *Caduc depuis #2102 : la vue n'est plus une alarme et le filet est remplacé par
   une vérification en lecture seule, cf. en tête.*

## Points d'attention restants (à partager avec l'équipe coop)

- **Chemins hors Prisma** (scripts SQL, backfills, migrations coop) : la double écriture ne
  les couvre pas — leçon du backfill de juillet. Le filet + la vue de divergences sont le
  rattrapage ; les prévenir que tout backfill doit soit passer par l'app, soit être signalé.
  *Depuis #2102, le filet est supprimé : seule la vue de divergences rend l'écart
  visible (et la vérification quotidienne, pour un lieu créé sans inscription).*
- **`source` = provenance des valeurs affichées** (décision dataspace, actée avec l'équipe
  Coop le 2026-09-09) : « Coop numérique » posé à chaque écriture coop, adoption comprise.
  Conséquences connues : un lieu dora adopté est publié `source='Coop numérique'` sur
  api.carto et data.gouv (plus exact), et les stats par source dériveront au fil des
  adoptions (dora ↓, Coop numérique ↑) — dérive voulue, pas un bug.
- **Bug des dates coop** : 12 086/12 708 lieux « modifiés » les 06-07/07 (bump de masse
  sans changement réel) — fausse la fraîcheur affichée et les arbitrages ; à corriger ou
  documenter côté coop.
