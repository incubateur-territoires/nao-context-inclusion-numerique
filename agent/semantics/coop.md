# Coop de la médiation numérique — réplique `coop` vue par l'agent

La Coop (coop-mediation-numerique) est l'application où les médiateurs numériques
déclarent leurs activités, leurs bénéficiaires et leurs lieux. Sa base Prisma est
répliquée dans le schéma `coop` de l'entrepôt. L'agent n'y accède que par des vues
`llm.coop_*`, sans donnée nominative (V178).

## Entités et clés

| Vue | Clé | Ce que c'est |
|-----|-----|--------------|
| `llm.coop_users` | `id` uuid | Compte Coop. Identité masquée : rôle, dates, drapeaux d'inscription, `siret` déclaré. **`llm.personne.coop_id` = `llm.coop_users.id`.** |
| `llm.coop_mediateurs` | `id` uuid ; `user_id` → `coop_users` | Profil médiateur d'un compte (compteurs d'activités, visibilité carto). |
| `llm.coop_coordinateurs` | `id` uuid ; `user_id` → `coop_users` | Profil coordinateur d'un compte. |
| `llm.coop_mediateurs_en_activite` | `mediateur_id` ⋈ `structure_id` | Lieux d'activité d'un médiateur. **`structure_id` pointe `coop_lieu_inclusion`, pas une structure.** |
| `llm.coop_mediateurs_coordonnes` | `mediateur_id` ⋈ `coordinateur_id` | Équipe : quel coordinateur suit quel médiateur. |
| `llm.coop_invitations_equipes` | `coordinateur_id`, `mediateur_id` | Invitations à rejoindre une équipe (courriel invité retiré). |
| `llm.coop_lieu_inclusion` | `id` uuid | Lieux d'activité côté Coop. Entité canonique : `llm.lieu_inclusion.structure_coop_id` = cet `id`. |
| `llm.coop_activites` | `id` uuid ; `mediateur_id` | Une activité déclarée (individuel, collectif, démarche). `structure_id` → `coop_lieu_inclusion` (lieu), `structure_employeuse_main_id` → `llm.structure_administrative` (employeuse du médiateur au moment de l'activité). Millions de lignes. |
| `llm.coop_accompagnements` | `activite_id` ⋈ `beneficiaire_id` | Qui a été accompagné dans quelle activité. Millions de lignes. |
| `llm.coop_beneficiaires` | `id` uuid ; `mediateur_id` | Bénéficiaires, identité et année de naissance retirées : ne restent que genre, tranche d'âge, statut social, commune. |
| `llm.coop_activite_coordination` | `id` uuid ; `coordinateur_id` | Activités de coordination (animation, événement, partenariat). |
| `llm.coop_tags`, `llm.coop_activite_tags`, `llm.coop_activite_coordination_tags` | | Étiquettes libres posées par les médiateurs et coordinateurs. |
| `llm.coop_partage_statistiques` | | Autorisations de partage de statistiques médiateur → coordinateur. |
| `llm.coop_cras_conseiller_numerique_v1` | `id` texte | Comptes rendus d'activité de l'ancienne plateforme Conseiller numérique (v1), importés. Historique antérieur à la Coop. |
| `llm.coop_rdv_*` | | Rendez-vous synchronisés depuis RDV Service Public (organisations, lieux, motifs, rendez-vous, participations). Les usagers RDV ne sont pas exposés. |

## Relations utiles

```
llm.personne.coop_id ─────────────────────► llm.coop_users.id
llm.coop_mediateurs.user_id ──────────────► llm.coop_users.id
llm.coop_coordinateurs.user_id ───────────► llm.coop_users.id
llm.coop_mediateurs_en_activite.structure_id ► llm.coop_lieu_inclusion.id   (un LIEU)
llm.coop_activites.mediateur_id ──────────► llm.coop_mediateurs.id
llm.coop_activites.structure_id ──────────► llm.coop_lieu_inclusion.id      (un LIEU)
llm.coop_activites.structure_employeuse_main_id ► llm.structure_administrative.id
llm.coop_accompagnements ─────────────────► activite_id ⋈ beneficiaire_id
llm.coop_beneficiaires.fusion_vers_id ────► llm.coop_beneficiaires.id (doublon fusionné)
llm.coop_lieu_inclusion.id ◄──────────────  llm.lieu_inclusion.structure_coop_id
```

## Recette : rattacher un compte Coop à son employeur

La Coop n'a plus de table d'emploi propre (`coop.employes_structures` et
`coop.structure_administrative` supprimées, V190) : l'employeuse vit dans l'entrepôt,
`main.personne_affectations_emploi`, une ligne par personne × structure × source.
L'employeuse courante déclarée dans la Coop = la ligne `source = 'coop'` et
`est_active`. Un SIRET porte **plusieurs** structures administratives (siège +
antennes) : joindre par l'id, jamais par SIRET. La seule jointure correcte :

```sql
LEFT JOIN llm.personne p
       ON p.coop_id = u.id
LEFT JOIN main.personne_affectations_emploi pae
       ON pae.personne_id = p.id
      AND pae.source = 'coop'
      AND pae.est_active               -- employeuse courante
LEFT JOIN llm.structure_administrative sa
       ON sa.id = pae.structure_administrative_id
```

Pour un coordinateur : `llm.coop_activite_coordination.coordinateur_id` →
`llm.coop_coordinateurs.id` → `user_id` → la jointure ci-dessus. S'il reste plus
d'une employeuse active (rare), prendre la plus récente (`DISTINCT ON (u.id) … ORDER
BY pae.updated_at DESC NULLS LAST, pae.created_at DESC`). Pas de dates d'emploi ici :
pour l'employeuse au moment d'une activité, lire
`llm.coop_activites.structure_employeuse_main_id`.

**Avant de livrer un export ligne à ligne, compter** : le résultat ne doit pas avoir
plus de lignes que la table de base filtrée (`SELECT count(*) FROM
llm.coop_activite_coordination WHERE suppression IS NULL`). S'il en a plus, une
jointure multiplie.

## Recette : rattacher une activité au lieu, à la personne et à l'employeuse

```sql
SELECT a.id, a.type, a.date, a.duree, a.lieu_code_insee, a.accompagnements_count,
       li.id AS lieu_id,                     -- NULL = à distance / à domicile
       p.id  AS personne_id,                 -- le médiateur dans l'entrepôt
       a.structure_employeuse_main_id        -- employeuse au moment de l'activité
FROM llm.coop_activites a
LEFT JOIN llm.lieu_inclusion li ON li.structure_coop_id = a.structure_id
LEFT JOIN llm.coop_mediateurs m ON m.id = a.mediateur_id
LEFT JOIN llm.personne p        ON p.coop_id = m.user_id
WHERE a.suppression IS NULL                  -- la vue ne filtre pas les supprimées
```

`structure_coop_id` et `coop_id` sont uniques : ces jointures ne multiplient pas les
lignes. Rattacher une activité à une structure = `structure_employeuse_main_id`
(→ `llm.structure_administrative.id`), pas l'employeuse actuelle du médiateur.

Bénéficiaires d'un ensemble d'activités : joindre `llm.coop_accompagnements acc ON
acc.activite_id = a.id` puis `llm.coop_beneficiaires b ON b.id = acc.beneficiaire_id` ;
`count(*)` = accompagnements, `count(DISTINCT b.id)` = bénéficiaires, répartitions par
`count(*) FILTER (WHERE b.genre = 'feminin')`, `b.statut_social`, `b.tranche_age_derivee`.

## Pièges

- Dans la Coop, `structure_id` désigne presque toujours un **lieu** (`coop_lieu_inclusion`)
  et non une structure employeuse : lire la relation avant de joindre.
- Suppression logique partout : `suppression` (timestamp) non nul = supprimé ; `deleted`
  sur `coop_users`. Les activités supprimées restent en base.
- Thématiques et matériels sont des codes snake_case (`banque_et_achats_en_ligne`,
  `prendre_en_main_du_materiel`, `email`…) : filtrer par `'email' = ANY(a.thematiques)`,
  jamais par un libellé avec espaces.
- Les ids Coop sont des uuid, ceux de l'entrepôt des entiers : ne jamais les comparer
  directement ; passer par `coop_id` / `structure_coop_id`.
