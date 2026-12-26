-- Suppression de Metabase et de ses vues dataviz (SEPT #2053).
--
-- Metabase (metabase.inclusion-numerique.anct.gouv.fr) est décommissionné :
-- plus d'utilisateurs ni de tableaux de bord à conserver (décision du
-- 2026-10-15, sans export). Le schéma dataviz reste, réduit à la seule vue
-- lieu_appariements_a_valider, conservée.
--
-- Vérifié avant suppression :
--   - aucune vue ni fonction hors dataviz ne dépend d'un objet dataviz
--     (pg_depend) ; seule dépendance interne : poste_pseudonymisee → poste ;
--   - MIN : aucune lecture (ses loaders lisent main.lieu_appariement et
--     recalculent les doublons ; dataviz figure seulement dans des
--     commentaires et dans la liste d'exclusion de sync-dataspace-migration.sh) ;
--   - Nao : dataviz est dans SCHEMAS_INTERDITS, le rôle nao_ro ne le lit pas ;
--   - Coop, Cartographie : aucune référence.
--
-- Deux objets servaient le pipeline et non Metabase :
--   - dataviz.personne_doublons_intra_source : table de travail du DAG
--     personne-reconciliation (photographie TRUNCATE + INSERT relue par la
--     garde d'ambiguïté de la fusion). Déplacée en
--     staging.personne__doublons_intra_source (données et grants conservés) ;
--   - dataviz.lieu_appariements_a_valider : file de revue des appariements,
--     comptée dans le bilan du DAG lieu-appariement. Conservée telle quelle.
--
-- Le rôle app_metabase est un utilisateur Scaleway (Terraform, dépôt
-- infrastructure) : il est supprimé côté infra. Ici, on lui retire tous ses
-- droits sur la base pour que cette suppression n'échoue pas.
--
-- DROP sans CASCADE : un dépendant inattendu fait échouer la migration.

-- 1. Table de travail du DAG personne-reconciliation → staging
ALTER TABLE dataviz.personne_doublons_intra_source SET SCHEMA staging;
ALTER TABLE staging.personne_doublons_intra_source
    RENAME TO personne__doublons_intra_source;

COMMENT ON TABLE staging.personne__doublons_intra_source IS
  'Doublons de personnes intra-source (même nom normalisé, même structure administrative, '
  'deux identifiants distincts de la même source). Photographie TRUNCATE+INSERT par le DAG '
  'personne-reconciliation, relue par sa garde d''ambiguïté. Non fusionnables côté entrepôt : '
  'à résoudre à la source (#1824). Ex-dataviz.personne_doublons_intra_source (#2053).';

-- 2. Vues Metabase (poste_pseudonymisee lit poste : supprimée avant).
--    IF EXISTS : les vues lisant coop ne sont pas recréées sur l'instance CI
--    fraîche (V151/V153/V163 conditionnelles).
DROP VIEW IF EXISTS dataviz.poste_pseudonymisee;
DROP VIEW IF EXISTS dataviz.poste;
DROP VIEW IF EXISTS dataviz.accompagnements;
DROP VIEW IF EXISTS dataviz.adresse;
DROP VIEW IF EXISTS dataviz.categorie_juridique;
DROP VIEW IF EXISTS dataviz.commune;
DROP VIEW IF EXISTS dataviz.commune_epci;
DROP VIEW IF EXISTS dataviz.departement;
DROP VIEW IF EXISTS dataviz.epci;
DROP VIEW IF EXISTS dataviz.indice_fragilite_numerique_commune;
DROP VIEW IF EXISTS dataviz.indice_fragilite_numerique_departement;
DROP VIEW IF EXISTS dataviz.lieux_inclusion_numerique;
DROP VIEW IF EXISTS dataviz.personne;
DROP VIEW IF EXISTS dataviz.personne_post_merge_log;
DROP VIEW IF EXISTS dataviz.personne_pseudonymisee;
DROP VIEW IF EXISTS dataviz.personnes_accompagnements;
DROP VIEW IF EXISTS dataviz.region;
DROP VIEW IF EXISTS dataviz.structure_post_merge_log;
DROP VIEW IF EXISTS dataviz.structures;
DROP VIEW IF EXISTS dataviz.structures_employeuses;
DROP VIEW IF EXISTS dataviz.tokens;
DROP VIEW IF EXISTS dataviz.tokens_to_renew;
DROP VIEW IF EXISTS dataviz.zonages;
DROP VIEW IF EXISTS dataviz.zone_france_ruralite_revital;
DROP VIEW IF EXISTS dataviz.zone_quartier_prio;

-- 3. Schéma dataviz conservé (lieu_appariements_a_valider) : seuls les
--    privilèges par défaut V005 de app_metabase sont retirés (rôle courant ici,
--    rôle sonum explicitement dans le bloc 4).
ALTER DEFAULT PRIVILEGES IN SCHEMA dataviz REVOKE SELECT ON TABLES FROM app_metabase;

-- 4. Droits restants du rôle app_metabase
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_metabase') THEN
        RETURN;
    END IF;

    EXECUTE 'REVOKE ALL ON staging.personne__doublons_intra_source FROM app_metabase';
    EXECUTE 'REVOKE ALL ON SCHEMA dataviz FROM app_metabase';
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'sonum') THEN
        EXECUTE 'ALTER DEFAULT PRIVILEGES FOR ROLE sonum IN SCHEMA dataviz '
                'REVOKE SELECT ON TABLES FROM app_metabase';
    END IF;
    IF to_regclass('dataviz.lieu_appariements_a_valider') IS NOT NULL THEN
        EXECUTE 'REVOKE ALL ON dataviz.lieu_appariements_a_valider FROM app_metabase';
    END IF;

    -- Schéma coop (lecture accordée hors Flyway ; absent de l'instance CI)
    IF EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'coop') THEN
        EXECUTE 'REVOKE ALL ON ALL TABLES IN SCHEMA coop FROM app_metabase';
        EXECUTE 'REVOKE ALL ON SCHEMA coop FROM app_metabase';
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'sonum') THEN
            EXECUTE 'ALTER DEFAULT PRIVILEGES FOR ROLE sonum IN SCHEMA coop '
                    'REVOKE SELECT ON TABLES FROM app_metabase';
        END IF;
    END IF;

    EXECUTE format('REVOKE CONNECT ON DATABASE %I FROM app_metabase', current_database());
END $$;

-- 5. Le commentaire V185 renvoyait vers une vue dataviz supprimée
DO $commentaire$
BEGIN
    IF to_regclass('main.lieu_inclusion') IS NOT NULL THEN
        COMMENT ON COLUMN main.lieu_inclusion.mediateurs_en_activite IS
            'Obsolète depuis V185 (SEPT #2102) : plus maintenu. Le nombre de '
            'médiateurs actifs d''un lieu coop se calcule à la lecture depuis '
            'coop.mediateurs_en_activite (cf. llm.lieu_inclusion).';
    END IF;
END
$commentaire$;
