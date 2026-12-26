-- V205 — Coquille dans le nom d'un grand réseau (MIN #2440).
--
-- V202 a créé le groupement 29 sous le nom « Conférération MJC ». On corrige le nom
-- sans toucher à V202 (déjà appliquée : la modifier casserait sa somme de contrôle Flyway).
-- MIN affiche ce nom depuis main.groupement ; la liste déroulante « Groupement » de
-- Mes utilisateurs le lit dans ressources/groupements.json, corrigé dans la PR MIN liée.
--
-- Mise à jour ciblée par id ET ancien nom : sans effet si le nom a déjà été corrigé.
-- Contrainte unique groupement_nom_ukey : aucun autre groupement ne porte ce nom.

UPDATE main.groupement
SET nom = 'Confédération MJC'
WHERE id = 29
  AND nom = 'Conférération MJC';
