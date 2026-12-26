-- ============================================================
-- V181 – SEPT #2074 : suppression de la gouvernance de test « zzz »
-- ============================================================
-- MIN embarquait en prod une gouvernance fictive (département « zzz »,
-- région « zz ») servant de bac à sable. Une préproduction existe : la
-- fixture est retirée de la base, les filtres « ≠ 'zzz' » de MIN deviennent
-- du code mort (PR MIN #2074, à déployer AVANT ce merge).
--
-- Analyse d'impact : docs/chantiers/2074-gouvernance-zzz/analyse-suppression-zzz.md
--   - périmètre limité au schéma min (+ vues llm.* qui suivent) ;
--   - aucune clé en CASCADE : suppression explicite, enfants d'abord ;
--   - suppression générique par code (pas par id) : une ligne zzz créée en
--     prod après l'analyse est aussi supprimée ;
--   - les structures administratives des membres sont réelles : conservées.
--
-- Idempotente : sur une base sans zzz (CI, dev réinitialisé), tout est no-op.
--
-- ⚠️ IRRÉVERSIBLE pour les données de la gouvernance (cf U181 : squelette
-- recréable, contenu seulement depuis une sauvegarde).

-- 1) Comptes rattachés à zzz --------------------------------------------------
-- DÉCISION PO (une ligne par compte). Valeurs possibles de `decision` :
--   'basculer_structure'        : rôle gestionnaire_structure sur structure_cible
--                                 (structure existante, non supprimée),
--                                 territoire et groupement détachés ; is_supprime
--                                 et is_super_admin inchangés
--   'supprimer'                 : suppression physique (les clés RESTRICT font
--                                 échouer la migration si le compte a des dépendants)
--   'desactiver'                : is_supprime = true, territoire détaché
--   'conserver_sans_territoire' : compte inchangé (actif ou non), territoire détaché
--   'reattribuer'               : territoire = departement_cible / region_cible
--                                 (codes réels, vérifiés)
-- Un compte zzz absent de cette liste est désactivé (avec NOTICE).
-- « Bascule en préprod » = compte recréé en préprod par l'équipe MIN, puis
-- 'desactiver' ici.
--
-- Décision PO du 2026-10-07 : comptes déjà connectés basculés en
-- gestionnaire_structure sur la structure de test 8092 (super-admin conservé) ;
-- comptes jamais connectés supprimés physiquement (aucun dépendant au
-- 2026-10-07 ; un dépendant apparu depuis fait échouer la migration).
CREATE TEMP TABLE decisions_2074 (
  utilisateur_id    integer PRIMARY KEY,
  decision          text NOT NULL
    CHECK (decision IN ('basculer_structure', 'supprimer', 'desactiver', 'conserver_sans_territoire', 'reattribuer')),
  departement_cible text,
  region_cible      text,
  structure_cible   integer,
  CHECK ((decision = 'reattribuer') = (coalesce(departement_cible, region_cible) IS NOT NULL)),
  CHECK ((decision = 'basculer_structure') = (structure_cible IS NOT NULL))
) ON COMMIT DROP;

INSERT INTO decisions_2074 (utilisateur_id, decision, departement_cible, region_cible, structure_cible) VALUES
  -- comptes déjà connectés : bascule sur la structure de test
  (5503, 'basculer_structure', NULL, NULL, 8092),  -- gestionnaire_departement, déjà supprimé, 1 connexion
  (5512, 'basculer_structure', NULL, NULL, 8092),  -- super-admin, déjà supprimé, 1 connexion
  (5513, 'basculer_structure', NULL, NULL, 8092),  -- super-admin actif, 1 connexion (super-admin conservé)
  -- comptes jamais connectés : suppression physique
  (5479, 'supprimer', NULL, NULL, NULL),           -- administrateur_dispositif, domaine d'exemple
  (5483, 'supprimer', NULL, NULL, NULL),           -- gestionnaire_region, déjà supprimé
  (5514, 'supprimer', NULL, NULL, NULL),           -- gestionnaire_departement, domaine fictif
  (5516, 'supprimer', NULL, NULL, NULL),           -- idem
  (5526, 'supprimer', NULL, NULL, NULL);           -- idem

DO $$
DECLARE
  r record;
BEGIN
  -- Cibles vérifiées seulement pour les comptes encore rattachés à zzz : sur
  -- une base sans la fixture (CI, dev réinitialisé), le bloc est sans effet.
  FOR r IN
    SELECT d.* FROM decisions_2074 d
    JOIN min.utilisateur u ON u.id = d.utilisateur_id
    WHERE (u.departement_code = 'zzz' OR u.region_code = 'zz')
      AND (
        (d.decision = 'reattribuer'
         AND ((d.departement_cible IS NOT NULL
               AND (d.departement_cible = 'zzz'
                    OR NOT EXISTS (SELECT 1 FROM min.departement dp WHERE dp.code = d.departement_cible)))
           OR (d.region_cible IS NOT NULL
               AND (d.region_cible = 'zz'
                    OR NOT EXISTS (SELECT 1 FROM min.region rg WHERE rg.code = d.region_cible)))))
        OR
        (d.decision = 'basculer_structure'
         AND NOT EXISTS (SELECT 1 FROM main.structure_administrative sa
                         WHERE sa.id = d.structure_cible AND sa.deleted_at IS NULL))
      )
  LOOP
    RAISE EXCEPTION 'V181 : cible invalide pour l''utilisateur % (% / % / structure %)',
      r.utilisateur_id, r.departement_cible, r.region_cible, r.structure_cible;
  END LOOP;

  FOR r IN
    SELECT u.id FROM min.utilisateur u
    WHERE (u.departement_code = 'zzz' OR u.region_code = 'zz')
      AND NOT EXISTS (SELECT 1 FROM decisions_2074 d WHERE d.utilisateur_id = u.id)
  LOOP
    RAISE NOTICE 'V181 : utilisateur % rattaché à zzz sans décision → désactivé', r.id;
  END LOOP;
END
$$;

UPDATE min.utilisateur u
SET role             = 'gestionnaire_structure',
    structure_id     = d.structure_cible,
    departement_code = NULL,
    region_code      = NULL,
    groupement_id    = NULL
FROM decisions_2074 d
WHERE d.utilisateur_id = u.id
  AND d.decision = 'basculer_structure'
  AND (u.departement_code = 'zzz' OR u.region_code = 'zz');

DELETE FROM min.utilisateur u
USING decisions_2074 d
WHERE d.utilisateur_id = u.id
  AND d.decision = 'supprimer'
  AND (u.departement_code = 'zzz' OR u.region_code = 'zz');

UPDATE min.utilisateur u
SET departement_code = d.departement_cible,
    region_code      = d.region_cible
FROM decisions_2074 d
WHERE d.utilisateur_id = u.id
  AND d.decision = 'reattribuer'
  AND (u.departement_code = 'zzz' OR u.region_code = 'zz');

UPDATE min.utilisateur u
SET departement_code = NULL,
    region_code      = NULL
WHERE (u.departement_code = 'zzz' OR u.region_code = 'zz')
  AND EXISTS (SELECT 1 FROM decisions_2074 d
              WHERE d.utilisateur_id = u.id AND d.decision = 'conserver_sans_territoire');

UPDATE min.utilisateur u
SET is_supprime      = true,
    departement_code = NULL,
    region_code      = NULL
WHERE (u.departement_code = 'zzz' OR u.region_code = 'zz');

-- 2) Contenu de la gouvernance, enfants d'abord -------------------------------
CREATE TEMP TABLE membres_2074 ON COMMIT DROP AS
  SELECT id FROM min.membre WHERE gouvernance_departement_code = 'zzz';
CREATE TEMP TABLE feuilles_2074 ON COMMIT DROP AS
  SELECT id FROM min.feuille_de_route WHERE gouvernance_departement_code = 'zzz';
CREATE TEMP TABLE actions_2074 ON COMMIT DROP AS
  SELECT id FROM min.action WHERE feuille_de_route_id IN (SELECT id FROM feuilles_2074);
CREATE TEMP TABLE demandes_2074 ON COMMIT DROP AS
  SELECT id FROM min.demande_de_subvention WHERE action_id IN (SELECT id FROM actions_2074);

DELETE FROM min.beneficiaire_subvention
WHERE demande_de_subvention_id IN (SELECT id FROM demandes_2074)
   OR membre_id IN (SELECT id FROM membres_2074);

DELETE FROM min.demande_de_subvention WHERE id IN (SELECT id FROM demandes_2074);

DELETE FROM min.co_financement
WHERE id_action IN (SELECT id FROM actions_2074)
   OR id_membre IN (SELECT id FROM membres_2074);

DELETE FROM min.porteur_action
WHERE action_id IN (SELECT id FROM actions_2074)
   OR membre_id IN (SELECT id FROM membres_2074);

DELETE FROM min.action WHERE id IN (SELECT id FROM actions_2074);

DELETE FROM min.feuille_de_route_document WHERE feuille_de_route_id IN (SELECT id FROM feuilles_2074);

DELETE FROM min.feuille_de_route WHERE id IN (SELECT id FROM feuilles_2074);

DELETE FROM min.comite WHERE gouvernance_departement_code = 'zzz';

-- feuille_de_route.porteur_id → membre est ON DELETE SET NULL : une feuille
-- d'une autre gouvernance portée par un membre zzz perdrait son porteur.
-- Aucune au 2026-10-07 ; NOTICE si le cas apparaît.
DO $$
DECLARE
  n integer;
BEGIN
  SELECT count(*) INTO n FROM min.feuille_de_route
  WHERE porteur_id IN (SELECT id FROM membres_2074);
  IF n > 0 THEN
    RAISE NOTICE 'V181 : % feuille(s) de route hors zzz perdent leur porteur (membre zzz)', n;
  END IF;
END
$$;

DELETE FROM min.membre WHERE id IN (SELECT id FROM membres_2074);

DELETE FROM min.gouvernance WHERE departement_code = 'zzz';

-- 3) Référentiel territorial de la fixture -------------------------------------
DELETE FROM min.departement_enveloppe WHERE departement_code = 'zzz';

DELETE FROM min.departement WHERE code = 'zzz';

DELETE FROM min.region r
WHERE r.code = 'zz'
  AND NOT EXISTS (SELECT 1 FROM min.departement d WHERE d.region_code = r.code);

-- 4) Contrôle final : plus aucune trace -----------------------------------------
DO $$
DECLARE
  restes text;
BEGIN
  SELECT string_agg(t, ', ') INTO restes FROM (
    SELECT 'min.region' t FROM min.region WHERE code = 'zz'
    UNION ALL SELECT 'min.departement' FROM min.departement WHERE code = 'zzz' OR region_code = 'zz'
    UNION ALL SELECT 'min.departement_enveloppe' FROM min.departement_enveloppe WHERE departement_code = 'zzz'
    UNION ALL SELECT 'min.gouvernance' FROM min.gouvernance WHERE departement_code = 'zzz'
    UNION ALL SELECT 'min.membre' FROM min.membre WHERE gouvernance_departement_code = 'zzz'
    UNION ALL SELECT 'min.comite' FROM min.comite WHERE gouvernance_departement_code = 'zzz'
    UNION ALL SELECT 'min.feuille_de_route' FROM min.feuille_de_route WHERE gouvernance_departement_code = 'zzz'
    UNION ALL SELECT 'min.utilisateur' FROM min.utilisateur WHERE departement_code = 'zzz' OR region_code = 'zz'
  ) s;
  IF restes IS NOT NULL THEN
    RAISE EXCEPTION 'V181 : lignes zzz restantes dans %', restes;
  END IF;
END
$$;
