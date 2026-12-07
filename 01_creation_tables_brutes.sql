-- ============================================================================
-- ÉTAPE 1 : CRÉATION DES 3 TABLES BRUTES (DONNÉES SIRH, ÉVALUATIONS, SONDAGE)
-- ============================================================================

-- Suppression préalable si besoin de relancer le script proprement
DROP TABLE IF EXISTS extrait_eval;
DROP TABLE IF EXISTS extrait_sondage;
DROP TABLE IF EXISTS extrait_sirh;

-- 1. Table principale SIRH (clé primaire : id_employee)
CREATE TABLE extrait_sirh (
    id_employee INT PRIMARY KEY,
    age INT,
    genre VARCHAR(20),
    revenu_mensuel INT,
    statut_marital VARCHAR(50),
    departement VARCHAR(100),
    poste VARCHAR(100),
    nombre_experiences_precedentes INT,
    nombre_heures_travailless INT,
    annee_experience_totale INT,
    annees_dans_l_entreprise INT,
    annees_dans_le_poste_actuel INT
);

-- 2. Table Évaluations (clé primaire : eval_number au format brut 'E_1', 'E_2'...)
-- Note : eval_number étant préfixé par 'E_', la clé étrangère vers id_employee
-- sera établie après nettoyage dans l'étape 2.
CREATE TABLE extrait_eval (
    satisfaction_employee_environnement INT,
    note_evaluation_precedente INT,
    niveau_hierarchique_poste INT,
    satisfaction_employee_nature_travail INT,
    satisfaction_employee_equipe INT,
    satisfaction_employee_equilibre_pro_perso INT,
    eval_number VARCHAR(20) PRIMARY KEY,
    note_evaluation_actuelle INT,
    heure_supplementaires VARCHAR(10),
    augementation_salaire_precedente VARCHAR(20)
);

-- 3. Table Sondage QVT (clé primaire : code_sondage, clé étrangère vers extrait_sirh)
CREATE TABLE extrait_sondage (
    a_quitte_l_entreprise VARCHAR(10),
    nombre_participation_pee INT,
    nb_formations_suivies INT,
    nombre_employee_sous_responsabilite INT,
    code_sondage INT PRIMARY KEY,
    distance_domicile_travail INT,
    niveau_education INT,
    domaine_etude VARCHAR(100),
    ayant_enfants VARCHAR(10),
    frequence_deplacement VARCHAR(50),
    annees_depuis_la_derniere_promotion INT,
    annes_sous_responsable_actuel INT,
    CONSTRAINT fk_sondage_sirh
        FOREIGN KEY (code_sondage)
        REFERENCES extrait_sirh (id_employee)
);