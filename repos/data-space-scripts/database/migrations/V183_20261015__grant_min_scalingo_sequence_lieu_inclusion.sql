-- MIN crée des lieux d'inclusion depuis son interface (SEPT #1495).
--
-- L'INSERT sur main.lieu_inclusion est déjà accordé à min_scalingo, mais la
-- séquence d'identité née avec la table (V162, lieu_inclusion_id_seq) ne
-- l'était pas : le premier INSERT sans id explicite échouerait en 42501
-- (« permission denied for sequence »). main.adresse_id_seq, elle, l'est.
--
-- Grant conditionnel (pattern V152/V156) : le rôle n'existe pas sur
-- l'instance fraîche du job CI test_migration. Pas d'undo (cohérent avec les
-- migrations de grants V053/V107/V111/V113/V156).
--
-- Vérification : SELECT has_sequence_privilege('min_scalingo', 'main.lieu_inclusion_id_seq', 'USAGE');

DO $grants$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'min_scalingo') THEN
        GRANT USAGE ON SEQUENCE main.lieu_inclusion_id_seq TO min_scalingo;
    END IF;
END
$grants$;
