-- ============================================================
-- V180 – Garde-fou d'exécution pour le rôle nao_ro (assistant Nao)
-- ============================================================
-- CONTEXTE (#1591) : logs Scalingo du 06/10/2026. Une requête de l'assistant
-- (COUNT DISTINCT sur plusieurs millions de lignes, écrite par le LLM) n'est
-- jamais revenue : dernière requête servie à 16:31:34, puis « The operation
-- timed out » côté agent à 16:37 et 16:43, et toutes les requêtes suivantes en
-- attente jusqu'à la coupure du routeur (60 s), jusqu'au redémarrage du
-- conteneur à 17:59. Même scénario une seconde fois dans la soirée. Une seule
-- requête bloquée rend donc l'assistant inutilisable pour tout le monde.
--
-- Côté base, on borne ce que nao_ro peut faire : une requête de plus de
-- deux minutes est annulée (les 40 indicateurs du tableau de bord s'exécutent
-- en moins de 10 s chacun), une transaction qui reste ouverte sans activité
-- est coupée, et les verrous ne sont jamais attendus plus de 10 s. Ces réglages
-- de rôle s'appliquent à chaque nouvelle session de nao_ro.
--
-- Rôle créé hors Flyway (scripts/create_user_nao_readonly.sql) : bloc
-- conditionnel, no-op en CI où le rôle n'existe pas.
-- Pas de NOTIFY pgrst : on ne touche pas au schéma api.*
-- ============================================================

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'nao_ro') THEN
    ALTER ROLE nao_ro SET statement_timeout = '120s';
    ALTER ROLE nao_ro SET idle_in_transaction_session_timeout = '60s';
    ALTER ROLE nao_ro SET lock_timeout = '10s';
  END IF;
END
$$;
