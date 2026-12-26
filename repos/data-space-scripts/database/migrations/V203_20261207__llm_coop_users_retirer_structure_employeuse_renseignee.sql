-- ============================================================
-- V203 – Schéma `llm` : retirer structure_employeuse_renseignee de llm.coop_users
-- ============================================================
-- CONTEXTE (demande Coop, 07/12) :
-- coop.users.structure_employeuse_renseignee n'est plus lue ni écrite par la
-- Coop (l'employeuse vient exclusivement de ProConnect). La migration Prisma
-- coop 20261207100000_supprimer_structure_employeuse_renseignee la supprime ;
-- elle est refusée en prod car llm.coop_users (V178) la sélectionne
-- explicitement, ce qui bloque toute mise en production de la Coop.
--
-- llm.coop_users est recréée à l'identique de V178 moins cette colonne
-- (commentaire de vue mis à jour).
--
-- Aucune vue ne dépend de llm.coop_users (pg_depend, dev).
-- Bloc défensif comme V178/V200 : schéma coop absent en CI / base neuve.
-- Pas de NOTIFY pgrst : on ne touche pas au schéma api.*
-- Après application en prod : `nao sync` (la colonne figure dans les
-- métadonnées générées du dépôt de contexte Nao, rien d'autre).
-- ============================================================

DO $coop$
BEGIN
  EXECUTE $v$
DROP VIEW IF EXISTS llm.coop_users
  $v$;
  BEGIN
    EXECUTE $v$
  CREATE VIEW llm.coop_users
    WITH (security_invoker = false) AS
  SELECT
      id,
      role::text AS role,
      email_verified,
      is_fixture,
      created,
      updated,
      deleted,
      last_login,
      last_seen,
      profil_inscription::text AS profil_inscription,
      lieux_activite_renseignes,
      inscription_validee,
      acceptation_cgu,
      has_seen_onboarding,
      onboarding_status::text AS onboarding_status,
      donnees_conseiller_numerique_v1_importees,
      donnees_coordinateur_conseiller_numerique_v1_importees,
      v1_imported,
      imported_lieux_from_dataspace,
      timezone,
      siret
  FROM coop.users
    $v$;

    EXECUTE $v$
  COMMENT ON VIEW llm.coop_users IS
    'Comptes de la Coop de la mediation numerique, identite masquee (ni nom, ni '
    'courriel, ni telephone). llm.personne.coop_id = cet id. Un compte a un profil '
    'mediateur (llm.coop_mediateurs.user_id) et/ou coordinateur '
    '(llm.coop_coordinateurs.user_id). role : admin | user. Suppression logique : '
    'deleted. Parcours d''inscription : profil_inscription, inscription_validee, '
    'lieux_activite_renseignes, onboarding_status.'
    $v$;
  EXCEPTION WHEN undefined_table OR undefined_column THEN
    RAISE NOTICE 'llm.coop_users ignorée (réplique coop incomplète) : %', SQLERRM;
  END;
END
$coop$;

-- Droits nao_ro (le DROP VIEW a emporté le grant de llm.coop_users)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'nao_ro')
     AND to_regclass('llm.coop_users') IS NOT NULL THEN
    GRANT SELECT ON llm.coop_users TO nao_ro;
  END IF;
END
$$;
