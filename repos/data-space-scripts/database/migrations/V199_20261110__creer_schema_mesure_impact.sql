-- Mesure d'impact : questionnaire anonyme rempli par les personnes accompagnées au numérique,
-- pilote avec le Sicoval (suite-gestionnaire-numerique, ADR-007).
-- Miroir de la migration Prisma MIN 20261110120000_creer_contexte_mesure_impact, qui ne sert
-- qu'aux bases locales et de test de MIN.
--
-- Contexte autonome dans un schéma dédié. Seul lien avec le reste de la base : une campagne
-- appartient à une structure (FK vers main.structure_administrative).
--
-- Une réponse est déposée une fois et n'est jamais modifiée. Son contenu est un JSON
-- « code de question → réponse », lu avec la version du questionnaire enregistrée à côté.
-- Les codes et les libellés vivent dans le code de MIN (src/domain/mesure-impact/).
-- L'heure de dépôt est arrondie à l'heure par MIN : précise, elle désignerait la séance de médiation.
--
-- Anti-abus du questionnaire public, sans adresse IP : chaque envoi en ligne porte une preuve de
-- travail (défi signé résolu par le navigateur). defi_consomme garde les défis déjà utilisés jusqu'à
-- leur échéance, pour qu'une preuve ne serve qu'une fois ; MIN y efface les défis échus.
--
-- Droits : MIN (min_scalingo) lit et écrit, le dataspace (app_python) lit, l'équipe MIN
-- (min_dev) a les mêmes droits que l'application sur les bases dev et test.
-- Aucune suppression ni modification d'objet existant : migration purement additive.

CREATE SCHEMA mesure_impact;
COMMENT ON SCHEMA mesure_impact IS
    'Mesure d''impact de l''inclusion numérique : campagnes de questionnaire et réponses des personnes accompagnées (MIN).';

CREATE TYPE mesure_impact.canal AS ENUM ('en_ligne', 'papier', 'telephone');

CREATE TABLE mesure_impact.campagne (
    id                    SERIAL         NOT NULL,
    identifiant_public    TEXT           NOT NULL,
    nom                   TEXT           NOT NULL,
    libelle_territoire    TEXT           NOT NULL,
    structure_id          INTEGER        NOT NULL,
    questionnaire_version TEXT           NOT NULL,
    ouverture             TIMESTAMPTZ(3) NOT NULL,
    fermeture             TIMESTAMPTZ(3),
    creation              TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT campagne_pkey PRIMARY KEY (id),
    CONSTRAINT campagne_structure_id_fkey
        FOREIGN KEY (structure_id) REFERENCES main.structure_administrative(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE UNIQUE INDEX campagne_identifiant_public_key ON mesure_impact.campagne (identifiant_public);
CREATE INDEX campagne_structure_id_idx ON mesure_impact.campagne (structure_id);

COMMENT ON TABLE mesure_impact.campagne IS
    'Campagne de questionnaire portée par une structure. Le questionnaire public est servi sur /questionnaire/<identifiant_public>.';
COMMENT ON COLUMN mesure_impact.campagne.libelle_territoire IS
    'Nom du territoire de la campagne, pour l''affichage (la dénomination SIRENE ne s''y prête pas).';
COMMENT ON COLUMN mesure_impact.campagne.questionnaire_version IS
    'Version du questionnaire proposée (ex. socle-v22), définie dans le code de MIN.';
COMMENT ON COLUMN mesure_impact.campagne.fermeture IS
    'Fin exclusive de la période de réponse ; NULL = campagne ouverte sans date de fin.';

CREATE TABLE mesure_impact.reponse (
    id                    SERIAL                NOT NULL,
    campagne_id           INTEGER               NOT NULL,
    questionnaire_version TEXT                  NOT NULL,
    canal                 mesure_impact.canal   NOT NULL,
    contenu               JSONB                 NOT NULL,
    depot                 TIMESTAMPTZ(3)        NOT NULL,

    CONSTRAINT reponse_pkey PRIMARY KEY (id),
    CONSTRAINT reponse_campagne_id_fkey
        FOREIGN KEY (campagne_id) REFERENCES mesure_impact.campagne(id) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE INDEX reponse_campagne_id_depot_idx ON mesure_impact.reponse (campagne_id, depot);

COMMENT ON TABLE mesure_impact.reponse IS
    'Réponse anonyme à une campagne, jamais modifiée après dépôt.';
COMMENT ON COLUMN mesure_impact.reponse.contenu IS
    'Réponses par code de question stable : {"q1": {"valeur": [...]}, "q9": {"valeur": "...", "pourquoi": "..."}, ...}.';
COMMENT ON COLUMN mesure_impact.reponse.canal IS
    'en_ligne : rempli par la personne ; papier, telephone : saisi par la structure.';
COMMENT ON COLUMN mesure_impact.reponse.depot IS
    'Heure du dépôt, arrondie à l''heure (minutes, secondes et millisecondes à zéro).';

CREATE TABLE mesure_impact.defi_consomme (
    signature  TEXT           NOT NULL,
    expiration TIMESTAMPTZ(3) NOT NULL,

    CONSTRAINT defi_consomme_pkey PRIMARY KEY (signature)
);

CREATE INDEX defi_consomme_expiration_idx ON mesure_impact.defi_consomme (expiration);

COMMENT ON TABLE mesure_impact.defi_consomme IS
    'Défis anti-abus déjà résolus par le questionnaire public, gardés jusqu''à leur échéance (aucune donnée sur la personne, aucune adresse IP).';
COMMENT ON COLUMN mesure_impact.defi_consomme.signature IS
    'Signature HMAC du défi, qui l''identifie.';

-- Droits. min_scalingo et min_dev n'existent pas sur la base neuve du job CI test_migration :
-- leurs droits ne sont posés que s'ils existent (motif de V183 et V198).
GRANT USAGE ON SCHEMA mesure_impact TO app_python;
GRANT SELECT ON ALL TABLES IN SCHEMA mesure_impact TO app_python;
ALTER DEFAULT PRIVILEGES IN SCHEMA mesure_impact
    GRANT SELECT ON TABLES TO app_python;

DO $droits_min$
DECLARE
    role_min TEXT;
BEGIN
    FOREACH role_min IN ARRAY ARRAY['min_scalingo', 'min_dev'] LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = role_min) THEN
            EXECUTE format('GRANT USAGE ON SCHEMA mesure_impact TO %I', role_min);
            EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA mesure_impact TO %I', role_min);
            EXECUTE format('GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA mesure_impact TO %I', role_min);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA mesure_impact GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO %I', role_min);
            EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA mesure_impact GRANT USAGE, SELECT ON SEQUENCES TO %I', role_min);
        END IF;
    END LOOP;
END
$droits_min$;
