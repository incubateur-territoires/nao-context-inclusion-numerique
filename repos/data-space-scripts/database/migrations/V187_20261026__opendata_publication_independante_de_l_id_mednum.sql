-- V187 : la publication opendata ne dépend plus de l'identifiant mednum
--         (ADR-003, SEPT #1943 / #2166)
--
-- AVANT. Les deux vues publiaient un lieu dès qu'il portait un identifiant
-- mednum **OU** qu'il était visible, et exposaient cet identifiant comme `id`.
-- Mesuré sur une copie de la prod le 26/10/2026 : 19 707 lignes publiées contre
-- 18 908 sur la carte, avec deux défauts de sens opposé —
--
--   * 90 lieux explicitement MASQUÉS par leur gestionnaire ou leur médiateur
--     étaient publiés quand même, parce qu'ils portaient encore un identifiant ;
--   * 709 lieux VISIBLES sans identifiant mednum étaient publiés avec un `id`
--     vide. Tous sont des lieux coop : 616 que mednum n'a jamais référencés
--     (lieux neufs, ou qui n'ont jamais rempli les conditions de publication
--     coop) et 93 qui ont perdu leur identifiant. Aucun lieu externe disparu
--     n'est dans ce lot : la désactivation des absents pose le drapeau et vide
--     l'identifiant dans le même UPDATE, donc un lieu externe disparu est bien
--     à `visible = false`.
--
-- APRÈS, suivant ADR-003 : la VISIBILITÉ répond seule de la publication, et
-- l'identifiant mednum redevient une donnée parmi d'autres.
--
--   * filtre : `visible_pour_cartographie_nationale` ET `deleted_at IS NULL` —
--     l'identifiant n'y entre plus ;
--   * `id` = l'identifiant du REGISTRE (`main.lieu_inclusion.id`), qui nous
--     appartient, ne bouge pas et existe pour tout lieu ;
--   * l'identifiant mednum reste publié, sous `id_cartographie_nationale` :
--     c'est la rétrocompatibilité du point 4 d'ADR-003, un lieu reste joignable
--     par son identifiant mednum.
--
-- Population publiée : 19 617 lignes — les 90 masqués sortent, les 709 entrent
-- avec un identifiant valide.
--
-- Pourquoi ici d'abord : `api.carto` expose le même identifiant et son
-- changement demande de prévenir le site de la carte. L'export opendata est
-- gelé depuis le 29/06/2026 (#2168), donc aucun consommateur ne lit cet `id`
-- en ce moment — c'est l'endroit où le découplage coûte le moins. ⚠️ Un
-- réutilisateur qui aurait conservé le fichier de juin verra ses clefs changer.
--
-- DROP + CREATE et non CREATE OR REPLACE : le type de la colonne `id` change
-- (varchar -> uuid rendu en texte), ce que le remplacement en place refuse.
-- Aucune vue ne dépend de ces deux-là (vérifié sur pg_depend) ; les GRANT sont
-- reposés, une vue recréée perd les siens.
--
-- Aucune donnée n'est touchée.

DROP VIEW IF EXISTS opendata.lieux_mednum;

CREATE VIEW opendata.lieux_mednum AS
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
    array_to_string(li.dispositif_programmes_nationaux, '|'::text) AS dispositif_programmes_nationaux,
    array_to_string(li.formations_labels, '|'::text) AS formations_labels,
    array_to_string(li.autres_formations_labels, '|'::text) AS autres_formations_labels,
    array_to_string(li.modalites_acces, '|'::text) AS modalites_acces,
    array_to_string(li.modalites_accompagnement, '|'::text) AS modalites_accompagnement,
    li.fiche_acces_libre,
    li.prise_rdv
   FROM main.lieu_inclusion li
     LEFT JOIN main.adresse a ON li.adresse_id = a.id
  WHERE li.deleted_at IS NULL AND li.visible_pour_cartographie_nationale;

COMMENT ON VIEW opendata.lieux_mednum IS
  'Lieux de médiation numérique au format MédNum. Source : main.lieu_inclusion. '
  'Depuis V187 (ADR-003) : publiés si visible ET non supprimé — l''identifiant '
  'mednum n''est plus un critère ; `id` est l''identifiant du registre, '
  '`id_cartographie_nationale` porte l''identifiant mednum quand il existe. '
  'pivot non renseigné depuis #1711 (pas de SIRET porté par les lieux).';

GRANT SELECT ON TABLE opendata.lieux_mednum TO app_python;

DROP VIEW IF EXISTS opendata.lieux_geojson;

CREATE VIEW opendata.lieux_geojson AS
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
            li.dispositif_programmes_nationaux,
            li.formations_labels,
            li.autres_formations_labels,
            li.modalites_acces,
            li.modalites_accompagnement,
            li.fiche_acces_libre,
            li.prise_rdv
           FROM main.lieu_inclusion li
             LEFT JOIN main.adresse a ON li.adresse_id = a.id
          WHERE li.deleted_at IS NULL AND li.visible_pour_cartographie_nationale
        )
 SELECT jsonb_build_object('type', 'FeatureCollection', 'features', json_agg(st_asgeojson(features.*)::jsonb)) AS jsonb_build_object
   FROM features;

COMMENT ON VIEW opendata.lieux_geojson IS
  'Même population que opendata.lieux_mednum, au format GeoJSON '
  '(FeatureCollection). Filtre et identifiants alignés depuis V187 (ADR-003).';

GRANT SELECT ON TABLE opendata.lieux_geojson TO app_python;
