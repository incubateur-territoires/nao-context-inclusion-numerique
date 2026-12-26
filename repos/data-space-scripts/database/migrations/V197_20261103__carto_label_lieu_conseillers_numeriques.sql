-- V197 — Le label de lieu « Conseillers numériques » est dérivé à la publication :
-- api.carto, opendata.lieux_mednum et opendata.lieux_geojson.
--
-- Constat : `dispositif_programmes_nationaux` ne contient plus « Conseillers
-- numériques » sur AUCUN lieu (registre, coop, api.carto, opendata ; base dev
-- synchronisée, 2026-11-03). Ce label n'a jamais été une saisie : la Coop le
-- dérive à l'export (`lieux-publies.query.ts` : lieu ⇒ label s'il compte un
-- médiateur visible à affectation idposte active), et il nous parvenait par le
-- fichier national. Deux ruptures l'ont fait disparaître :
--   - V162 (09/09) : api.carto ne lit plus que le registre, qui ne porte pas la
--     valeur dérivée ;
--   - !1042 (27/10) : l'ingestion lit le fichier national HORS Coop — dernier
--     fichier avec les lieux Coop le 26/10 : 7 237 lieux Coop labellisés.
-- Effets publics : logo Conseiller numérique absent des fiches et de la liste
-- (cartographie : `isConum`), filtre « Dispositifs > Conseillers numériques » vide.
--
-- Règle : un lieu publié porte « Conseillers numériques » s'il affiche au moins un
-- médiateur conseiller numérique en poste, soit une ligne de
-- main.personne_visibilite_carto avec `expose` ET `est_cn` (affectation idposte
-- active, V196). Le label s'AJOUTE aux dispositifs déclarés (union, comme la Coop) :
-- une source externe qui le déclare le garde.
--
-- Décision du 2026-11-03 : dérivation dans les vues publiées seulement, pour
-- l'instant. Le registre n'est pas écrit (double écriture Coop, vue
-- main.lieu_divergences_coop) ; conséquence assumée : MIN, qui lit
-- main.lieu_inclusion, ne voit toujours pas le label.
--
-- Effet mesuré (transaction annulée, base dev du 2026-11-03) : lieux publiés
-- labellisés 0 → 5 095 sur api.carto, même nombre sur opendata.lieux_mednum.
--
-- CREATE OR REPLACE : colonnes, types, grants et commentaires inchangés ;
-- aucune vue ne dépend de ces trois-là (V187, V192).
--
-- Garde de base neuve (même motif que V192) : la règle lit
-- main.personne_visibilite_carto, absente sans schéma coop.

DO $mig197$
BEGIN
    IF to_regclass('main.personne_visibilite_carto') IS NULL THEN
        RAISE NOTICE 'main.personne_visibilite_carto absente (schéma coop absent : CI / base neuve) : V197 ignorée.';
        RETURN;
    END IF;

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
                jsonb_strip_nulls(jsonb_agg(jsonb_build_object('prenom', pv.prenom, 'nom', pv.nom, 'label', pv.label, 'email', pv.email, 'telephone', pv.telephone))) AS mediateurs,
                bool_or(pv.est_cn) AS a_conseiller_numerique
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
        CASE
            WHEN COALESCE(personnes.a_conseiller_numerique, false)
             AND NOT ('Conseillers numériques'::main.dispositif_programme_national
                      = ANY (COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])))
            THEN COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])
                 || 'Conseillers numériques'::main.dispositif_programme_national
            ELSE li.dispositif_programmes_nationaux
        END AS dispositif_programmes_nationaux,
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
      'existe. pivot non renseigné depuis #1711 (pas de SIRET porté par les lieux). '
      'Depuis V197 : « Conseillers numériques » est ajouté à dispositif_programmes_nationaux '
      'quand le lieu affiche au moins un conseiller numérique en poste (expose ET est_cn).'
    $v$;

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
        array_to_string(
            CASE
                WHEN COALESCE(cn.a_conseiller_numerique, false)
                 AND NOT ('Conseillers numériques'::main.dispositif_programme_national
                          = ANY (COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])))
                THEN COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])
                     || 'Conseillers numériques'::main.dispositif_programme_national
                ELSE li.dispositif_programmes_nationaux
            END, '|'::text) AS dispositif_programmes_nationaux,
        array_to_string(li.formations_labels, '|'::text) AS formations_labels,
        array_to_string(li.autres_formations_labels, '|'::text) AS autres_formations_labels,
        array_to_string(li.modalites_acces, '|'::text) AS modalites_acces,
        array_to_string(li.modalites_accompagnement, '|'::text) AS modalites_accompagnement,
        li.fiche_acces_libre,
        li.prise_rdv
       FROM main.lieu_inclusion li
         LEFT JOIN main.adresse a ON li.adresse_id = a.id
         LEFT JOIN ( SELECT DISTINCT pv.lieu_id, true AS a_conseiller_numerique
                       FROM main.personne_visibilite_carto pv
                      WHERE pv.expose AND pv.est_cn) cn ON cn.lieu_id = li.id
      WHERE li.deleted_at IS NULL AND li.visible_pour_cartographie_nationale
    $v$;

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
                CASE
                    WHEN COALESCE(cn.a_conseiller_numerique, false)
                     AND NOT ('Conseillers numériques'::main.dispositif_programme_national
                              = ANY (COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])))
                    THEN COALESCE(li.dispositif_programmes_nationaux, '{}'::main.dispositif_programme_national[])
                         || 'Conseillers numériques'::main.dispositif_programme_national
                    ELSE li.dispositif_programmes_nationaux
                END AS dispositif_programmes_nationaux,
                li.formations_labels,
                li.autres_formations_labels,
                li.modalites_acces,
                li.modalites_accompagnement,
                li.fiche_acces_libre,
                li.prise_rdv
               FROM main.lieu_inclusion li
                 LEFT JOIN main.adresse a ON li.adresse_id = a.id
                 LEFT JOIN ( SELECT DISTINCT pv.lieu_id, true AS a_conseiller_numerique
                               FROM main.personne_visibilite_carto pv
                              WHERE pv.expose AND pv.est_cn) cn ON cn.lieu_id = li.id
              WHERE li.deleted_at IS NULL AND li.visible_pour_cartographie_nationale
            )
     SELECT jsonb_build_object('type', 'FeatureCollection', 'features', json_agg(st_asgeojson(features.*)::jsonb)) AS jsonb_build_object
       FROM features
    $v$;
END
$mig197$;

NOTIFY pgrst, 'reload schema';
