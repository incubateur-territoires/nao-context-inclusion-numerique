-- V204 — api.carto ne publie plus le téléphone des médiateurs.
--
-- Constat (SEPT/MIN #2431, 10/12/2026) : la liste `mediateurs` de chaque lieu
-- publiait `telephone`, lu en direct sur le compte Coop (coop.users.phone,
-- normalisé E.164), à défaut sur le dossier CoNum. Ce numéro remonte de
-- ProConnect : c'est souvent un numéro PERSONNEL, que les médiateurs n'ont pas
-- choisi de rendre public. Nombreuses réclamations. La cartographie a déjà
-- cessé de l'afficher (anct-cartographie-nationale/cartographie c796fc7), mais
-- l'API le servait toujours (consommée aussi par Data Inclusion).
--
-- Ce que V204 change : `mediateurs` = prenom, nom, label, email. La clé
-- `telephone` disparaît. Toutes les autres colonnes d'api.carto sont
-- inchangées, dont `telephone` du LIEU (téléphone d'accueil, donnée
-- d'organisation, publique par construction).
--
-- Hors périmètre : main.personne_visibilite_carto garde sa colonne `telephone`
-- (vue interne, non exposée ; la retirer imposerait un DROP en cascade de
-- main.lieu_dispositifs, api.carto et opendata.*).
--
-- CREATE OR REPLACE : colonnes et types identiques (mediateurs reste jsonb).
-- Garde de base neuve (V192/V197/V198) : api.carto lit
-- main.personne_visibilite_carto, absente sans schéma coop (CI).

DO $mig204$
BEGIN
    IF to_regclass('main.personne_visibilite_carto') IS NULL
       OR to_regclass('main.lieu_dispositifs') IS NULL THEN
        RAISE NOTICE 'main.personne_visibilite_carto / main.lieu_dispositifs absentes (schéma coop absent : CI / base neuve) : V204 sans effet.';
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
                jsonb_strip_nulls(jsonb_agg(jsonb_build_object('prenom', pv.prenom, 'nom', pv.nom, 'label', pv.label, 'email', pv.email))) AS mediateurs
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
END
$mig204$;

NOTIFY pgrst, 'reload schema';
