-- ============================================================
-- V191 – SEPT #2178 : suppression de min.membre.type
-- ============================================================
-- min.membre.type était la « typologie » saisie d'un membre de gouvernance :
-- champ libre, vide pour près de la moitié des membres confirmés, aux libellés
-- hétérogènes, qui rangeait les préfectures parmi les collectivités. Les
-- indicateurs du tableau de bord gouvernances de MIN en étaient faussés.
--
-- Depuis la PR MIN #2179 (mergée le 2026-10-27), la typologie d'un membre est
-- le libellé INSEE de la catégorie juridique de sa structure
-- (main.structure_administrative.categorie_juridique ->
-- reference.categories_juridiques), et la préfecture départementale est le
-- membre « prefecture-<département> ». La colonne n'a plus aucun lecteur ni
-- écrivain (MIN, dataspace, coop, cartographie vérifiés).
--
-- Seul dépendant en base : la vue llm.membre (V177), recréée sans la colonne
-- (même allowlist dynamique, commentaires et grant nao_ro reposés).
--
-- ⚠️ Séquencement : Prisma lit toutes les colonnes d'un modèle — la PR MIN
-- #2179 (champ `type` retiré de MembreRecord) doit être DÉPLOYÉE avant le
-- merge de cette migration (appliquée automatiquement en prod).
-- ⚠️ Nao : RULES.md et agent/semantics/tableau-de-bord-min.md décrivent les
-- indicateurs avec llm.membre.type — les réécrire et lancer `nao sync` après
-- application en prod.
--
-- Ordre : dépendant d'abord, puis la colonne SANS CASCADE — si un dépendant
-- inattendu subsiste en prod, la migration échoue au lieu de le supprimer en
-- silence.
--
-- ⚠️ IRRÉVERSIBLE pour les données (cf U191).

DROP VIEW IF EXISTS llm.membre;

ALTER TABLE min.membre DROP COLUMN IF EXISTS type;

-- `contact` et `contact_technique` (text) = emails personnels. Exclus.
DO $$
DECLARE cols text;
BEGIN
  SELECT string_agg(quote_ident(c.column_name), ', ' ORDER BY a.ord)
    INTO cols
  FROM unnest(ARRAY[
         'id','gouvernance_departement_code','statut','categorie_membre',
         'is_coporteur','nom','siret_ridet','old_uuid','structure_id',
         'date_suppression'
       ]) WITH ORDINALITY AS a(name, ord)
  JOIN information_schema.columns c
    ON c.table_schema = 'min' AND c.table_name = 'membre'
   AND c.column_name = a.name;
  EXECUTE format(
    'CREATE VIEW llm.membre WITH (security_invoker = false) AS SELECT %s FROM min.membre',
    cols);
END
$$;

COMMENT ON VIEW llm.membre IS
  'Membres des gouvernances departementales. id = identifiant metier TEXTE '
  '(ex. epci-200068641-31), pas un entier. structure_id pointe une structure '
  'administrative. Typologie d''un membre = categorie juridique INSEE de sa '
  'structure (llm.structure_administrative.categorie_juridique -> '
  'reference.categories_juridiques). Prefecture departementale = membre dont '
  'l''id commence par prefecture-.';

COMMENT ON COLUMN llm.membre.statut IS
  'candidat | confirme | supprimer. Suppression LOGIQUE : la ligne reste en base, '
  'seul le statut bascule et date_suppression se remplit. Ne jamais conclure a une '
  'suppression, ni a une absence, sans avoir lu cette colonne.';

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'nao_ro') THEN
    GRANT SELECT ON llm.membre TO nao_ro;
  END IF;
END
$$;
