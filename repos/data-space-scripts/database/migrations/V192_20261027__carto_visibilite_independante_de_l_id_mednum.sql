-- V192 : api.carto ne dépend plus de l'identifiant mednum (ADR-003, SEPT #2166)
--
-- AVANT. La vue exposait `structure_cartographie_nationale_id` comme `id` ET
-- filtrait sur `IS NOT NULL`. L'identifiant portait donc deux rôles
-- incompatibles : identité publique du lieu, et condition de son affichage.
-- V187 a déjà levé la conflation côté opendata ; cette migration la lève sur la
-- carte, dernière pièce d'ADR-003.
--
-- Quatre symptômes en découlaient, longtemps traités séparément :
--
--   * la RÉAPPARITION était impossible (#2166). L'extinction nocturne baissait
--     le drapeau ET vidait l'identifiant dans le même UPDATE — parce que le
--     drapeau seul ne suffisait pas à retirer le lieu de l'opendata (V145
--     combinait les deux en OR). Or la réactivation se joint sur cet
--     identifiant : la vider supprimait sa seule clef. Mesuré le 26/10/2026 :
--     1 032 lignes externes éteintes identifiant vidé, 0 identifiant conservé,
--     384 avec un jumeau vivant — le record est revenu et a été recréé ;
--   * un lieu créé dans MIN n'apparaissait jamais faute d'identifiant (#1495) ;
--   * un lieu coop neuf attendait l'aller-retour complet par mednum
--     (publication coop → mednum-cli → fichier national → pose de
--     l'identifiant) avant d'exister publiquement, alors que son état était
--     déjà correct dans le registre ;
--   * 90 lieux masqués restaient publiés en opendata (corrigé par V187).
--
-- APRÈS, suivant ADR-003 :
--
--   * la VISIBILITÉ répond seule de l'affichage : `visible` ET non supprimé ;
--   * `id` est l'identifiant du REGISTRE (`main.lieu_inclusion.id`), qui nous
--     appartient et ne bouge pas ;
--   * `id_cartographie_nationale` porte l'identifiant mednum quand il existe —
--     rétrocompatibilité du point 4 de l'ADR, un lieu reste accessible par son
--     identifiant mednum courant ;
--   * `structure_cartographie_nationale_id` redevient une clef de corrélation
--     avec le fichier national, au même rang que `structure_coop_id` et
--     `main.lieu_appariement`. Elle n'est plus jamais vidée (voir le changement
--     jumeau dans etl/load/carto_integration_lieux.py, sql_desactiver_absents).
--
-- ⚠️ CHANGEMENT DE CONTRAT pour les consommateurs. `api.carto.id` change de
-- nature : identifiant mednum (texte composite, instable, recomposé en amont à
-- chaque fusion) → identifiant du registre. Les consommateurs sont à prévenir.
-- Le site de la carte garde sa propre copie, mais elle n'a AUCUN TTL : elle est
-- rafraîchie par le DAG carto-cache-reset-lieux-modifies (*/10 * * * *), donc le
-- changement de contrat atteint le public en une dizaine de minutes, pas en
-- quelques heures. La marge vient de la PR carto #228 (mergée et déployée le
-- 28/10, v6.29.0), qui indexe les lieux par les DEUX clefs et garde vivantes les
-- URL portant l'identifiant mednum.
--
-- DROP + CREATE obligatoires : `id` passe de varchar à text, ce qu'un
-- CREATE OR REPLACE VIEW refuse. Aucune vue ne dépend d'api.carto (vérifié).
-- L'option « hybride » (identifiant mednum quand il existe, le nôtre sinon) a
-- été écartée par l'ADR : elle ferait cohabiter deux natures d'identifiant dans
-- le même champ, c'est-à-dire l'ambiguïté actuelle déplacée.

-- ⚠️ GARDE DE BASE NEUVE. `main.personne_visibilite_carto`, lue par la vue, est
-- créée par V186 À L'INTÉRIEUR d'un bloc qui sort dès que le schéma coop est
-- absent — « Schéma coop absent (CI/base neuve) : V186 ignorée. » Sur la base
-- neuve du job `test_migration` la vue n'existe donc pas, et ce CREATE VIEW
-- échouait : pipeline rouge depuis le 27/10. Même motif défensif que V178, V186
-- et V190, mais gardé sur la dépendance RÉELLE plutôt que sur le schéma coop.
--
-- Dette assumée et tracée : ces gardes font que 20 migrations n'exécutent PAS
-- la même chose en CI qu'en production — le CI ne prouve donc rien à leur
-- sujet, il prouve seulement qu'elles savent ne rien faire. Le remède de fond
-- est un contrat coop bootstrappé dans Flyway, comme le CI bootstrappe déjà les
-- rôles et les bases (V000_*) : SEPT #2200, qui retirera cette garde avec les
-- 19 autres.
DO $mig192$
BEGIN
    IF to_regclass('main.personne_visibilite_carto') IS NULL THEN
        RAISE NOTICE 'main.personne_visibilite_carto absente (schéma coop absent : CI / base neuve) : V192 ignorée.';
        RETURN;
    END IF;

    EXECUTE $v$DROP VIEW IF EXISTS api.carto$v$;

    EXECUTE $v$
    CREATE VIEW api.carto AS
     WITH courriels AS (
             SELECT li_1.id,
                string_agg(v.value, '|'::text) AS courriels_concat
               FROM main.lieu_inclusion li_1,
                LATERAL jsonb_each_text(jsonb_extract_path(li_1.contact, VARIADIC ARRAY['courriels'::text])) v(key, value)
              WHERE v.key = 'email'::text
              GROUP BY li_1.id
            ), personnes AS (
             SELECT pv.lieu_id,
                jsonb_strip_nulls(jsonb_agg(jsonb_build_object('prenom', pv.prenom, 'nom', pv.nom, 'label', pv.label, 'email', pv.email, 'telephone', pv.telephone))) AS mediateurs
               FROM main.personne_visibilite_carto pv
              WHERE pv.expose
              GROUP BY pv.lieu_id
            )
     SELECT li.id::text AS id,
        li.structure_cartographie_nationale_id AS id_cartographie_nationale,
        '00000000000000'::character varying(14) AS pivot,
        COALESCE(li.nom_usage, li.nom) AS nom,
        jsonb_build_object('numero_voie', a.numero_voie, 'repetition', a.repetition, 'nom_voie', a.nom_voie, 'code_postal', a.code_postal, 'commune', a.nom_commune, 'code_insee', a.code_insee) AS adresse,
        st_y(a.geom) AS latitude,
        st_x(a.geom) AS longitude,
        li.typologies AS typologie,
        jsonb_extract_path_text(li.contact, VARIADIC ARRAY['telephone'::text]) AS telephone,
        courriels.courriels_concat AS courriels,
        jsonb_extract_path_text(li.contact, VARIADIC ARRAY['site_web'::text]) AS site_web,
        li.horaires,
        li.presentation_resume,
        li.presentation_detail,
        li.source,
        li.itinerance,
        COALESCE(li.updated_at, li.created_at) AS date_maj,
        li.services,
        li.publics_specifiquement_adresses,
        li.prise_en_charge_specifique,
        li.frais_a_charge,
        li.dispositif_programmes_nationaux,
        li.formations_labels,
        li.autres_formations_labels,
        li.modalites_acces,
        li.modalites_accompagnement,
        li.prise_rdv,
        personnes.mediateurs
       FROM main.lieu_inclusion li
         LEFT JOIN main.adresse a ON a.id = li.adresse_id
         LEFT JOIN courriels ON courriels.id = li.id
         LEFT JOIN personnes ON personnes.lieu_id = li.id
      WHERE li.visible_pour_cartographie_nationale = true AND li.deleted_at IS NULL
    $v$;

    EXECUTE $v$
    COMMENT ON VIEW api.carto IS
      'Lieux publiés sur la cartographie nationale. Source : main.lieu_inclusion. '
      'Depuis V192 (ADR-003, #2166) : affichés si visible ET non supprimé — '
      'l''identifiant mednum n''est plus un critère ; `id` est l''identifiant du '
      'registre, `id_cartographie_nationale` porte l''identifiant mednum quand il '
      'existe. pivot non renseigné depuis #1711 (pas de SIRET porté par les lieux).'
    $v$;

    EXECUTE $v$GRANT SELECT ON TABLE api.carto TO postgrest_anct_carto$v$;
    EXECUTE $v$GRANT SELECT ON TABLE api.carto TO postgrest_anct_data_incl$v$;
END
$mig192$;
