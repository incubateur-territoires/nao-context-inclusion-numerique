-- V206 — api.get_carto_mediateur applique la même visibilité qu'api.carto.
--
-- Renumérotée V205 → V206 (collision avec V205_20261215, nom Confédération
-- MJC, déjà appliquée en dev et en prod : 205.20261214 était refusée hors
-- ordre par apply_migration_dev).
--
-- Constat (GitLab #240, SEPT #2413) : la recherche de médiateurs par nom de la
-- cartographie nationale (barre de recherche, route /api/mediateurs/search →
-- rpc/get_carto_mediateur) filtrait encore sur main.personne.is_visible. Cette
-- colonne est une copie figée depuis le décommissionnement de la branche
-- personnes du coop-dag (2026-08-11) : le choix réel du médiateur vit dans
-- coop.mediateurs.is_visible, qu'api.carto lit en direct depuis V164/V165.
-- Conséquence : un médiateur masqué dans la Coop après le 11/08 restait
-- trouvable par son nom (et l'inverse : masqué à tort s'il s'est rendu visible).
--
-- Ce que V206 change : la fonction lit main.personne_visibilite_carto
-- (WHERE expose), la règle unique de publication d'un médiateur sur un lieu.
-- Un médiateur est trouvable par son nom exactement sur les lieux où api.carto
-- le liste dans `mediateurs` :
--   - visibilité Coop lue en direct (coop.mediateurs.is_visible) ;
--   - compte Coop non supprimé, affectation au lieu active ;
--   - emploi autorisé selon le profil CN / AC / autre (V165, V196) — remplace
--     l'ancien critère « emploi actif hors Aidants Connect » ;
--   - ex-CN sans choix de visibilité après rupture masqué (V186) ;
--   - lieu publié : visible_pour_cartographie_nationale ET deleted_at IS NULL
--     (le filtre deleted_at manquait).
--
-- Contrat inchangé : même signature (name text) RETURNS SETOF jsonb, mêmes
-- clés, `id` = structure_cartographie_nationale_id (lieux sans identifiant
-- cartographie toujours exclus, comme avant). CREATE OR REPLACE conserve les
-- grants (postgrest_anct_carto) et SECURITY DEFINER.
--
-- Garde de base neuve (V192/V197/V198/V204) : main.personne_visibilite_carto
-- est absente sans schéma coop (CI) → V206 sans effet.

DO $mig206$
BEGIN
    IF to_regclass('main.personne_visibilite_carto') IS NULL THEN
        RAISE NOTICE 'main.personne_visibilite_carto absente (schéma coop absent : CI / base neuve) : V206 sans effet.';
        RETURN;
    END IF;

    EXECUTE $f$
    CREATE OR REPLACE FUNCTION api.get_carto_mediateur(name text)
     RETURNS SETOF jsonb
     LANGUAGE plpgsql
     SECURITY DEFINER
    AS $function$
    BEGIN
        SET pg_trgm.similarity_threshold = 0.5;

        RETURN QUERY
        SELECT jsonb_build_object(
            'nom', pv.nom,
            'prenom', pv.prenom,
            'lieux', jsonb_agg(
                jsonb_build_object(
                'id', li.structure_cartographie_nationale_id,
                'pivot', '00000000000000'::character varying(14),
                'nom', li.nom,
                'commune', adresse.nom_commune,
                'code_postal', adresse.code_postal,
                'code_insee', adresse.code_insee,
                'adresse', concat_ws(' '::text, adresse.numero_voie, adresse.repetition, adresse.nom_voie),
                'complement_adresse', NULL::text,
                'latitude', st_y(adresse.geom),
                'longitude', st_x(adresse.geom)
                )
            )
        )
        FROM main.personne_visibilite_carto pv
        INNER JOIN main.lieu_inclusion li ON li.id = pv.lieu_id
        LEFT JOIN main.adresse ON li.adresse_id = adresse.id
        WHERE name % (pv.prenom || ' ' || pv.nom)
            AND pv.expose
            AND li.structure_cartographie_nationale_id IS NOT NULL
            AND li.visible_pour_cartographie_nationale
            AND li.deleted_at IS NULL
        GROUP BY pv.nom, pv.prenom
        ORDER BY similarity(pv.prenom || ' ' || pv.nom, name) DESC;
    END;
    $function$
    $f$;

    COMMENT ON FUNCTION api.get_carto_mediateur(text) IS
$c$Obtenir les lieux d'activité d'un médiateur à partir de ses nom et prénom.
L'ordre nom-prénom, prénom-nom n'a pas d'impact, la recherche est insensible à la casse et permissive à des fautes de frappe grâce à l'usage des trigrammes.
Uniquement les personnes ayant un score de similarité > 0.5 seront prises en compte.
Un médiateur n'est trouvable que sur les lieux où il est publié sur la cartographie (même règle que la liste des médiateurs d'api.carto) : les personnes ayant choisi dans la Coop de ne pas apparaître publiquement ne sont pas prises en compte.
Depuis #1711 (suppression du lien lieu ↔ SA), le champ « pivot » (SIRET/RNA) n'est plus renseigné.$c$;
END
$mig206$;

NOTIFY pgrst, 'reload schema';
