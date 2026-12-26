-- ============================================================
-- V190 – Schéma `llm` : retirer les vues de l'ancien modèle employeuse Coop
-- ============================================================
-- CONTEXTE (ADR-002 coop, échange final) :
-- La Coop lit l'employeuse dans `main` depuis le 06/08 et n'écrit plus dans
-- coop.structure_administrative, coop.employes_structures ni dans la colonne
-- coop.activites.structure_employeuse_id. Elle va les supprimer (migration
-- Prisma coop) ; en prod, les vues V178 suivantes bloquent ce DROP :
--   * llm.coop_structure_administrative  (SELECT … FROM coop.structure_administrative)
--   * llm.coop_employes_structures       (SELECT * FROM coop.employes_structures)
--   * llm.coop_activites                 (expose structure_employeuse_id)
--
-- CHOIX : suppression, pas de réécriture sur main. Les équivalents existent
-- déjà pour nao_ro :
--   * employeuse : llm.structure_administrative (vue curée sur
--     main.structure_administrative) ;
--   * emploi : main.personne_affectations_emploi (SELECT direct nao_ro).
-- llm.coop_activites est recréée à l'identique de V178 moins
-- structure_employeuse_id ; structure_employeuse_main_id (-> llm.structure_
-- administrative) reste exposée et est renseignée sur toutes les lignes.
--
-- Aucune vue ne dépend des trois vues retirées/recréées (pg_depend, dev).
-- Bloc défensif comme V178 : schéma coop absent en CI / base neuve.
-- Pas de NOTIFY pgrst : on ne touche pas au schéma api.*
-- Après application en prod : `nao sync` (Nao référence ces vues dans
-- RULES.md et agent/semantics/coop.md).
-- ============================================================

DROP VIEW IF EXISTS llm.coop_structure_administrative;
DROP VIEW IF EXISTS llm.coop_employes_structures;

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
      v1_cra_id_pg,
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
