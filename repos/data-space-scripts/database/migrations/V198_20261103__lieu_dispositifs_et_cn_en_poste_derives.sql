-- V198 — Valeurs dérivées « conseiller numérique » : une définition, des vues,
-- aucun stockage (DS-ADR-004).
--
-- Constat : la règle « personne conseillère numérique en poste » (affectation
-- idposte active) était écrite trois fois — min.personne_enrichie, V196
-- (main.personne_visibilite_carto), et dans la Coop — et le label de lieu
-- « Conseillers numériques » deux fois (export Coop, V197). MIN, qui lit
-- main.lieu_inclusion, ne voyait pas le label : le registre ne porte que les
-- dispositifs DÉCLARÉS (la Coop n'écrit pas la colonne, cf. lieu.registre.transfer.ts).
--
-- Ce que V198 pose :
--   1. main.conseiller_numerique_en_poste (personne_id) — LA définition :
--      affectation main.personne_affectations_emploi source idposte active
--      (elle-même pilotée par date_rupture IS NULL). Sans dépendance coop :
--      créée sur toute base, CI comprise.
--   2. main.lieu_dispositifs — les dispositifs d'un lieu, déclarés + dérivés :
--        dispositifs_declares            colonne du registre, telle quelle ;
--        a_conseiller_numerique_en_poste  au moins un CN en poste en activité sur le
--                                         lieu (compte coop non supprimé), masqué ou
--                                         non → usage INTERNE (MIN) ;
--        a_conseiller_numerique_affiche   au moins un CN en poste AFFICHÉ (expose) →
--                                         usage PUBLIC : un CN masqué ne doit pas
--                                         être révélé par le label ;
--        dispositifs_publics / dispositifs_internes = déclarés ∪ « Conseillers
--                                         numériques » selon le drapeau correspondant.
--      Décision du 2026-11-03 : deux drapeaux, même fait filtré ou non par le
--      choix de visibilité.
--   3. Rebranchements, à colonnes et types identiques (CREATE OR REPLACE) :
--        main.personne_visibilite_carto.est_cn  → conseiller_numerique_en_poste
--        min.personne_enrichie.est_actuellement_conseiller_numerique → idem
--        api.carto, opendata.lieux_mednum, opendata.lieux_geojson
--          → lieu_dispositifs.dispositifs_publics (remplace le calcul en ligne de V197)
--   4. SELECT sur les deux vues pour min_scalingo / min_dev (rôles absents en CI).
--
-- Effet attendu : AUCUN changement de valeur publiée (mesuré, transaction annulée,
-- base dev du 2026-11-03) — même est_cn, même est_actuellement_conseiller_numerique,
-- même api.carto / opendata. Nouveau : dispositifs_internes, consommé par MIN.
--
-- Garde de base neuve (V192/V197) : lieu_dispositifs et les rebranchements lisent
-- main.personne_visibilite_carto, absente sans schéma coop.

CREATE OR REPLACE VIEW main.conseiller_numerique_en_poste AS
SELECT DISTINCT pae.personne_id
  FROM main.personne_affectations_emploi pae
 WHERE pae.source::text = 'idposte'::text
   AND pae.est_active = true;

COMMENT ON VIEW main.conseiller_numerique_en_poste IS
  'Définition unique (DS-ADR-004, V198) : une personne est conseillère numérique en poste '
  'si elle a une affectation main.personne_affectations_emploi de source idposte active '
  '(est_active pilotée par date_rupture IS NULL). Lue par main.personne_visibilite_carto, '
  'min.personne_enrichie et main.lieu_dispositifs.';

DO $mig198$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'min_scalingo') THEN
        GRANT SELECT ON main.conseiller_numerique_en_poste TO min_scalingo;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'min_dev') THEN
        GRANT SELECT ON main.conseiller_numerique_en_poste TO min_dev;
    END IF;

    IF to_regclass('main.personne_visibilite_carto') IS NULL THEN
        RAISE NOTICE 'main.personne_visibilite_carto absente (schéma coop absent : CI / base neuve) : V198 limitée à main.conseiller_numerique_en_poste.';
        RETURN;
    END IF;

    -- 1. est_cn lit la définition unique (V196 réécrite, colonnes identiques).
    EXECUTE $v$
    CREATE OR REPLACE VIEW main.personne_visibilite_carto AS
    SELECT s.personne_id,
           s.lieu_id,
           s.prenom,
           s.nom,
           s.lieu_actif,
           s.compte_coop_actif,
           s.visible_coop,
           s.est_cn,
           s.est_ac,
           s.a_emploi_actif_non_ac,
           s.emploi_autorise,
           (s.lieu_actif AND s.compte_coop_actif AND s.visible_coop AND s.emploi_autorise
            AND NOT s.rupture_sans_choix) AS expose,
           CASE
               WHEN NOT s.lieu_actif        THEN 'lieu_inactif'
               WHEN NOT s.compte_coop_actif THEN 'compte_coop_supprime'
               WHEN NOT s.visible_coop      THEN 'masque_coop'
               WHEN s.rupture_sans_choix    THEN 'rupture_sans_choix_visibilite'
               WHEN NOT s.emploi_autorise   THEN 'cn_sans_emploi_actif'
           END AS motif_exclusion,
           ARRAY( SELECT labels.lbl
                  FROM ( SELECT 1 AS ord, 'Conseiller Numerique'::text AS lbl WHERE s.est_cn
                         UNION ALL
                         SELECT 2, 'Aidant Connect'::text WHERE s.est_ac
                         UNION ALL
                         SELECT 3, 'Médiateur numérique'::text WHERE NOT s.est_cn AND NOT s.est_ac) labels
                  ORDER BY labels.ord) AS label,
           s.email,
           s.telephone,
           s.personne_active,
           s.derniere_rupture,
           s.rupture_sans_choix,
           s.a_ete_cn
    FROM ( SELECT pal.personne_id,
                  pal.lieu_id,
                  p.prenom,
                  p.nom,
                  (p.deleted_at IS NULL) AS personne_active,
                  pal.est_active AS lieu_actif,
                  (u.deleted IS NULL) AS compte_coop_actif,
                  (m.is_visible IS DISTINCT FROM false) AS visible_coop,
                  flags.est_cn,
                  flags.a_ete_cn,
                  flags.est_ac,
                  flags.a_emploi_actif_non_ac,
                  (flags.est_ac
                   OR flags.a_ete_cn AND flags.a_emploi_actif_non_ac
                   OR NOT flags.a_ete_cn AND NOT flags.est_ac) AS emploi_autorise,
                  COALESCE(NULLIF(btrim(u.email), ''::text),
                           (p.contact -> 'idposte'::text) ->> 'mail_pro'::text) AS email,
                  COALESCE(main.normaliser_telephone(u.phone),
                           (p.contact -> 'idposte'::text) ->> 'telephone'::text) AS telephone,
                  contrats.derniere_rupture,
                  (contrats.derniere_rupture IS NOT NULL
                   AND NOT contrats.a_contrat_actif
                   AND (m.visibilite_choisie_le IS NULL
                        OR m.visibilite_choisie_le
                           < (contrats.derniere_rupture::timestamp AT TIME ZONE 'Europe/Paris') AT TIME ZONE 'UTC'))
                    AS rupture_sans_choix
           FROM main.personne_affectations_lieu pal
           JOIN main.personne p ON p.id = pal.personne_id
           JOIN coop.users u ON u.id = p.coop_id
           JOIN coop.mediateurs m ON m.user_id = u.id
           CROSS JOIN LATERAL (
               SELECT (EXISTS ( SELECT 1 FROM main.conseiller_numerique_en_poste cnp
                                WHERE cnp.personne_id = p.id)) AS est_cn,
                      (p.conseiller_numerique_id IS NOT NULL OR p.cn_pg_id IS NOT NULL) AS a_ete_cn,
                      (EXISTS ( SELECT 1 FROM main.personne_affectations_emploi pa_ac
                                WHERE pa_ac.personne_id = p.id
                                  AND pa_ac.source::text = 'aidants-connect'::text
                                  AND pa_ac.est_active = true)) AS est_ac,
                      (EXISTS ( SELECT 1 FROM main.personne_affectations_emploi pa_emp
                                WHERE pa_emp.personne_id = p.id
                                  AND pa_emp.est_active = true
                                  AND pa_emp.source::text <> 'aidants-connect'::text)) AS a_emploi_actif_non_ac
           ) flags
           CROSS JOIN LATERAL (
               SELECT max(c.date_rupture) FILTER (WHERE c.date_rupture <= j.jour) AS derniere_rupture,
                      COALESCE(bool_or(c.id IS NOT NULL
                                       AND (c.date_debut IS NULL OR c.date_debut <= j.jour)
                                       AND (c.date_rupture IS NULL OR c.date_rupture > j.jour)),
                               false) AS a_contrat_actif
               FROM (SELECT (now() AT TIME ZONE 'Europe/Paris')::date AS jour) j
               LEFT JOIN main.contrat c ON c.personne_id = p.id
           ) contrats
         ) s
    $v$;

    -- 2. MIN : même définition.
    EXECUTE $v$
 CREATE OR REPLACE VIEW min.personne_enrichie AS
 WITH personne_avec_status AS (
         SELECT p.id,
            p.prenom,
            p.nom,
            p.contact,
            p.aidant_connect_id,
            p.conseiller_numerique_id,
            p.cn_pg_id,
            p.coop_id,
            p.is_coordinateur,
            p.is_mediateur,
            p.formation_fne_ac,
            p.profession_ac,
            p.nb_accompagnements_ac,
            p.created_at,
            p.updated_at,
            p.edited_by,
            p.deleted_at,
            p.deleted_by,
                CASE
                    WHEN p.is_mediateur = true THEN 'mediateur'::text
                    WHEN p.is_mediateur = false OR p.is_mediateur IS NULL THEN 'aidant_numerique'::text
                    ELSE NULL::text
                END AS type_accompagnateur,
            (EXISTS ( SELECT 1
                   FROM main.personne_affectations_emploi pae
                  WHERE pae.personne_id = p.id AND pae.source::text = 'aidants-connect'::text AND pae.est_active = true)) AS labellisation_aidant_connect,
                CASE
                    WHEN p.is_mediateur = true AND (EXISTS ( SELECT 1
                       FROM main.personne_affectations_emploi pae
                      WHERE pae.personne_id = p.id AND pae.est_active = true AND (pae.source::text = ANY (ARRAY['idposte'::character varying::text, 'coop'::character varying::text])))) THEN true
                    ELSE false
                END AS est_actuellement_mediateur_en_poste,
                CASE
                    WHEN (p.is_mediateur = false OR p.is_mediateur IS NULL) AND (EXISTS ( SELECT 1
                       FROM main.personne_affectations_emploi pae
                      WHERE pae.personne_id = p.id AND pae.source::text = 'aidants-connect'::text AND pae.est_active = true)) THEN true
                    ELSE false
                END AS est_actuellement_aidant_numerique_en_poste
           FROM main.personne p
        )
 SELECT id,
    prenom,
    nom,
    contact,
    aidant_connect_id,
    conseiller_numerique_id,
    cn_pg_id,
    coop_id,
    is_coordinateur,
    is_mediateur,
    formation_fne_ac,
    profession_ac,
    nb_accompagnements_ac,
    created_at,
    updated_at,
    edited_by,
    deleted_at,
    deleted_by,
    type_accompagnateur,
    labellisation_aidant_connect,
    est_actuellement_mediateur_en_poste,
    est_actuellement_aidant_numerique_en_poste,
        CASE
            WHEN (EXISTS ( SELECT 1
               FROM main.conseiller_numerique_en_poste cnp
              WHERE cnp.personne_id = personne_avec_status.id)) THEN true
            ELSE false
        END AS est_actuellement_conseiller_numerique,
        CASE
            WHEN is_coordinateur = true AND (est_actuellement_mediateur_en_poste = true OR est_actuellement_aidant_numerique_en_poste = true) THEN true
            ELSE false
        END AS est_actuellement_coordo_actif,
    ( SELECT pae.structure_administrative_id
           FROM main.personne_affectations_emploi pae
          WHERE pae.personne_id = personne_avec_status.id AND pae.est_active = true
          ORDER BY pae.structure_administrative_id
         LIMIT 1) AS structure_employeuse_id
   FROM personne_avec_status
    $v$;

    -- 3. Dispositifs d'un lieu, déclarés + dérivés.
    EXECUTE $v$
    CREATE VIEW main.lieu_dispositifs AS
     WITH cn AS (
             SELECT pv.lieu_id,
                bool_or(pv.lieu_actif AND pv.compte_coop_actif) AS a_conseiller_numerique_en_poste,
                bool_or(pv.expose) AS a_conseiller_numerique_affiche
               FROM main.personne_visibilite_carto pv
              WHERE pv.est_cn
              GROUP BY pv.lieu_id
            )
     SELECT li.id AS lieu_id,
        li.dispositif_programmes_nationaux AS dispositifs_declares,
        COALESCE(cn.a_conseiller_numerique_en_poste, false) AS a_conseiller_numerique_en_poste,
        COALESCE(cn.a_conseiller_numerique_affiche, false) AS a_conseiller_numerique_affiche,
        CASE
            WHEN COALESCE(cn.a_conseiller_numerique_affiche, false)
             AND NOT ('Conseillers numériques'::main.dispositif_programme_national
                      = ANY (COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])))
            THEN COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])
                 || 'Conseillers numériques'::main.dispositif_programme_national
            ELSE li.dispositif_programmes_nationaux
        END AS dispositifs_publics,
        CASE
            WHEN COALESCE(cn.a_conseiller_numerique_en_poste, false)
             AND NOT ('Conseillers numériques'::main.dispositif_programme_national
                      = ANY (COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])))
            THEN COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])
                 || 'Conseillers numériques'::main.dispositif_programme_national
            ELSE li.dispositif_programmes_nationaux
        END AS dispositifs_internes
       FROM main.lieu_inclusion li
         LEFT JOIN cn ON cn.lieu_id = li.id
    $v$;

    EXECUTE $v$
    COMMENT ON VIEW main.lieu_dispositifs IS
      'Dispositifs d''un lieu, déclarés (registre) + dérivés (DS-ADR-004, V198). '
      '« Conseillers numériques » est ajouté à dispositifs_publics si un conseiller en poste '
      'est affiché sur la carte (expose), à dispositifs_internes si un conseiller en poste '
      'exerce sur le lieu, masqué ou non. dispositifs_publics : api.carto, opendata ; '
      'dispositifs_internes : MIN. Ne jamais recopier ces valeurs dans main.lieu_inclusion.'
    $v$;

    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'min_scalingo') THEN
        GRANT SELECT ON main.lieu_dispositifs TO min_scalingo;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'min_dev') THEN
        GRANT SELECT ON main.lieu_dispositifs TO min_dev;
    END IF;

    -- 4. Vues publiées : le label vient de lieu_dispositifs (remplace le calcul V197).
    EXECUTE $v$
    CREATE OR REPLACE VIEW api.carto AS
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
        ld.dispositifs_publics AS dispositif_programmes_nationaux,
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
         LEFT JOIN main.lieu_dispositifs ld ON ld.lieu_id = li.id
      WHERE li.visible_pour_cartographie_nationale = true AND li.deleted_at IS NULL    $v$;

    EXECUTE $v$
    CREATE OR REPLACE VIEW opendata.lieux_mednum AS
    SELECT li.id::text AS id,
        li.structure_cartographie_nationale_id AS id_cartographie_nationale,
        '00000000000000'::character varying(14) AS pivot,
        li.nom,
        a.nom_commune AS commune,
        a.code_postal,
        a.code_insee,
        concat_ws(' '::text, a.numero_voie, a.repetition, a.nom_voie) AS adresse,
        li.complement_adresse,
        st_y(a.geom) AS latitude,
        st_x(a.geom) AS longitude,
        array_to_string(li.typologies, '|'::text) AS typologie,
        li.contact ->> 'telephone'::text AS telephone,
        ( SELECT string_agg(v.value, '|'::text) AS string_agg
               FROM jsonb_each_text(li.contact -> 'courriels'::text) v(key, value)
              WHERE v.key = 'email'::text) AS courriels,
        li.contact ->> 'site_web'::text AS site_web,
        li.horaires,
        li.presentation_resume,
        li.presentation_detail,
        li.source,
        array_to_string(li.itinerance, '|'::text) AS itinerance,
        NULL::text AS structure_parente,
        COALESCE(li.updated_at, li.created_at) AS date_maj,
        array_to_string(li.services, '|'::text) AS services,
        array_to_string(li.publics_specifiquement_adresses, '|'::text) AS publics_specifiquement_adresses,
        array_to_string(li.prise_en_charge_specifique, '|'::text) AS prise_en_charge_specifique,
        array_to_string(li.frais_a_charge, '|'::text) AS frais_a_charge,
        array_to_string(ld.dispositifs_publics, '|'::text) AS dispositif_programmes_nationaux,
        array_to_string(li.formations_labels, '|'::text) AS formations_labels,
        array_to_string(li.autres_formations_labels, '|'::text) AS autres_formations_labels,
        array_to_string(li.modalites_acces, '|'::text) AS modalites_acces,
        array_to_string(li.modalites_accompagnement, '|'::text) AS modalites_accompagnement,
        li.fiche_acces_libre,
        li.prise_rdv
       FROM main.lieu_inclusion li
         LEFT JOIN main.adresse a ON li.adresse_id = a.id
         LEFT JOIN main.lieu_dispositifs ld ON ld.lieu_id = li.id
      WHERE li.deleted_at IS NULL AND li.visible_pour_cartographie_nationale    $v$;

    EXECUTE $v$
    CREATE OR REPLACE VIEW opendata.lieux_geojson AS
    WITH features AS (
             SELECT a.geom,
                li.id::text AS id,
                li.structure_cartographie_nationale_id AS id_cartographie_nationale,
                NULL::character varying AS siret,
                NULL::character varying AS rna,
                li.nom,
                jsonb_build_object('numero_voie', a.numero_voie, 'repetition', a.repetition, 'nom_voie', a.nom_voie, 'complement_adresse', li.complement_adresse, 'code_postal', a.code_postal, 'nom_commune', a.nom_commune, 'code_insee', a.code_insee, 'clef_interop', a.clef_interop, 'code_ban', a.code_ban) AS adresse,
                li.typologies,
                jsonb_strip_nulls(jsonb_build_object('telephone', li.contact -> 'telephone'::text, 'site_web', li.contact -> 'site_web'::text, 'courriels', ( SELECT jsonb_object_agg(v.key, v.value) AS jsonb_object_agg
                       FROM jsonb_each(li.contact -> 'courriels'::text) v(key, value)
                      WHERE v.key = 'email'::text))) AS contacts,
                li.horaires,
                li.presentation_resume,
                li.presentation_detail,
                li.source,
                li.itinerance,
                li.services,
                li.publics_specifiquement_adresses,
                li.prise_en_charge_specifique,
                li.frais_a_charge,
                ld.dispositifs_publics AS dispositif_programmes_nationaux,
                li.formations_labels,
                li.autres_formations_labels,
                li.modalites_acces,
                li.modalites_accompagnement,
                li.fiche_acces_libre,
                li.prise_rdv
               FROM main.lieu_inclusion li
                 LEFT JOIN main.adresse a ON li.adresse_id = a.id
                 LEFT JOIN main.lieu_dispositifs ld ON ld.lieu_id = li.id
              WHERE li.deleted_at IS NULL AND li.visible_pour_cartographie_nationale
            )
     SELECT jsonb_build_object('type', 'FeatureCollection', 'features', json_agg(st_asgeojson(features.*)::jsonb)) AS jsonb_build_object
       FROM features    $v$;
END
$mig198$;

NOTIFY pgrst, 'reload schema';
