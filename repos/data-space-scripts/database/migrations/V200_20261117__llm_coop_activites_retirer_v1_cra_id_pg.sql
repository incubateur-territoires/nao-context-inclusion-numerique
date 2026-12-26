-- ============================================================
-- V200 – Schéma `llm` : retirer v1_cra_id_pg de llm.coop_activites
-- ============================================================
-- CONTEXTE (demande Coop, 17/11) :
-- coop.activites.v1_cra_id_pg est vide sur toute la prod et n'est plus lue
-- par le code Coop (absente du schéma Prisma). La Coop va la supprimer
-- (migration Prisma coop) ; llm.coop_activites (V190) la sélectionne
-- explicitement, ce qui ferait échouer leur DROP COLUMN.
--
-- llm.coop_activites est recréée à l'identique de V190 moins v1_cra_id_pg
-- (v1_cra_id, identifiant texte du CRA v1, reste exposé).
--
-- Aucune vue ne dépend de llm.coop_activites (pg_depend, dev).
-- Bloc défensif comme V178/V190 : schéma coop absent en CI / base neuve.
-- Pas de NOTIFY pgrst : on ne touche pas au schéma api.*
-- Après application en prod : `nao sync` (la colonne figure dans les
-- métadonnées générées du dépôt de contexte Nao, rien d'autre).
-- ============================================================

DO $coop$
BEGIN
  EXECUTE $v$
DROP VIEW IF EXISTS llm.coop_activites
  $v$;
  BEGIN
    EXECUTE $v$
  CREATE VIEW llm.coop_activites
    WITH (security_invoker = false) AS
  SELECT
      id,
      type::text AS type,
      mediateur_id,
      date,
      duree,
      structure_id,
      structure_employeuse_main_id,
      lieu_code_postal,
      lieu_commune,
      lieu_code_insee,
      type_lieu::text AS type_lieu,
      autonomie::text AS autonomie,
      structure_de_redirection::text AS structure_de_redirection,
      oriente_vers_structure,
      materiel::text[] AS materiel,
      thematiques::text[] AS thematiques,
      llm.masquer_coordonnees(titre_atelier) AS titre_atelier,
      niveau::text AS niveau,
      accompagnements_count,
      rdv_id,
      rdv_service_public_id,
      v1_cra_id,
      v1_permanence_id,
      v1_structure_id,
      creation,
      modification,
      suppression
  FROM coop.activites
    $v$;

    EXECUTE $v$
  COMMENT ON VIEW llm.coop_activites IS
    'Activites declarees par les mediateurs (type individuel | collectif | '
    'demarche). mediateur_id -> llm.coop_mediateurs ; structure_id -> '
    'llm.coop_lieu_inclusion (le LIEU de l''activite, NULL si a distance / a '
    'domicile) ; structure_employeuse_main_id -> llm.structure_administrative '
    '(l''employeuse du mediateur au moment de l''activite). Beneficiaires : '
    'llm.coop_accompagnements (activite_id). Textes libres (notes, precisions '
    'de demarche) retires. Plusieurs millions de lignes : toujours agreger ou '
    'filtrer par date. Pour un agregat deja rapproche de l''entrepot, preferer '
    'llm.activites_coop.'
    $v$;
  EXCEPTION WHEN undefined_table OR undefined_column THEN
    RAISE NOTICE 'llm.coop_activites ignorée (réplique coop incomplète) : %', SQLERRM;
  END;
END
$coop$;

-- Droits nao_ro (le DROP VIEW a emporté le grant de llm.coop_activites)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'nao_ro')
     AND to_regclass('llm.coop_activites') IS NOT NULL THEN
    GRANT SELECT ON llm.coop_activites TO nao_ro;
  END IF;
END
$$;
