-- ============================================================================
-- ÉTAPE 2 : NETTOYAGE, JOINTURE, ANALYSE DESCRIPTIVE ET FEATURE ENGINEERING
-- Base : technova_rh_p4_ia (PostgreSQL)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- REQUÊTE 1 : NETTOYAGE DES 3 TABLES, JOINTURE ET FEATURE ENGINEERING COMPLET
-- (Respecte la syntaxe CTE WITH ... AS sans sous-requêtes imbriquées)
-- ----------------------------------------------------------------------------
-- Vue jointure "v_rh_analytique" à consulter si besoin dans l'aborescence de gauche
CREATE OR REPLACE VIEW v_rh_analytique AS
WITH sirh_clean AS (
    -- Suppression de la colonne constante 'nombre_heures_travailless' (toujours = 80)
    -- Conservation de id_employee (pseudonymisé) pour la jointure
    SELECT
        id_employee,
        age,
        genre,
        revenu_mensuel,
        statut_marital,
        departement,
        poste,
        nombre_experiences_precedentes,
        annee_experience_totale,
        annees_dans_l_entreprise,
        annees_dans_le_poste_actuel
    FROM extrait_sirh
),

eval_clean AS (
    -- Extraction de l'identifiant numérique depuis 'E_1' -> 1
    -- Conversion de '11 %' (texte) en entier (11) et correction de la faute d'orthographe
    SELECT
        CAST(REPLACE(eval_number, 'E_', '') AS INT) AS id_employee,
        satisfaction_employee_environnement,
        note_evaluation_precedente,
        niveau_hierarchique_poste,
        satisfaction_employee_nature_travail,
        satisfaction_employee_equipe,
        satisfaction_employee_equilibre_pro_perso,
        note_evaluation_actuelle,
        heure_supplementaires,
        CAST(TRIM(REPLACE(augementation_salaire_precedente, '%', '')) AS INT) AS augmentation_salaire_precedente_pct
    FROM extrait_eval
),

sondage_clean AS (
    -- Suppression des colonnes sans variance ('nombre_employee_sous_responsabilite', 'ayant_enfants')
    -- Renommage de 'code_sondage' en 'id_employee' et correction de 'annes_sous_responsable_actuel'
    SELECT
        code_sondage AS id_employee,
        a_quitte_l_entreprise,
        nombre_participation_pee,
        nb_formations_suivies,
        distance_domicile_travail,
        niveau_education,
        domaine_etude,
        frequence_deplacement,
        annees_depuis_la_derniere_promotion,
        annes_sous_responsable_actuel AS annees_sous_responsable_actuel
    FROM extrait_sondage
),

df_jointure AS (
    -- Jointure interne 1:1 des 3 sources nettoyées sur id_employee (1 470 salariés)
    SELECT
        s.id_employee,
        q.a_quitte_l_entreprise,
        s.age,
        s.genre,
        s.revenu_mensuel,
        s.statut_marital,
        s.departement,
        s.poste,
        s.nombre_experiences_precedentes,
        s.annee_experience_totale,
        s.annees_dans_l_entreprise,
        s.annees_dans_le_poste_actuel,
        e.satisfaction_employee_environnement,
        e.note_evaluation_precedente,
        e.niveau_hierarchique_poste,
        e.satisfaction_employee_nature_travail,
        e.satisfaction_employee_equipe,
        e.satisfaction_employee_equilibre_pro_perso,
        e.note_evaluation_actuelle,
        e.heure_supplementaires,
        e.augmentation_salaire_precedente_pct,
        q.nombre_participation_pee,
        q.nb_formations_suivies,
        q.distance_domicile_travail,
        q.niveau_education,
        q.domaine_etude,
        q.frequence_deplacement,
        q.annees_depuis_la_derniere_promotion,
        q.annees_sous_responsable_actuel
    FROM sirh_clean AS s
    INNER JOIN eval_clean AS e
        ON s.id_employee = e.id_employee
    INNER JOIN sondage_clean AS q
        ON s.id_employee = q.id_employee
),

medianes_echelon AS (
    -- Calcul de la médiane salariale par échelon hiérarchique (équivalent groupby.transform('median'))
    SELECT
        niveau_hierarchique_poste,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY revenu_mensuel) AS mediane_salaire_echelon
    FROM df_jointure
    GROUP BY niveau_hierarchique_poste
),

medianes_promotion AS (
    -- Calcul de la médiane d'ancienneté sans promotion par ancienneté dans l'entreprise
    SELECT
        annees_dans_l_entreprise,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY annees_depuis_la_derniere_promotion) AS mediane_promo_anciennete
    FROM df_jointure
    GROUP BY annees_dans_l_entreprise
),

df_feature_engineering AS (
    -- Migration complète des variables métier créées en Python
    SELECT
        j.*,
        -- 1. Cohérence salariale par rapport à la médiane de son échelon hiérarchique
        ROUND((j.revenu_mensuel::NUMERIC / me.mediane_salaire_echelon::NUMERIC), 4) AS ratio_salaire_median_echelon,

        -- 2. Retard de promotion relatif par rapport aux pairs de même ancienneté
        (j.annees_depuis_la_derniere_promotion - mp.mediane_promo_anciennete) AS retard_promotion_relatif,

        -- 3. Stabilité managériale sur le poste actuel (+1 contre la division par 0)
        ROUND((j.annees_sous_responsable_actuel::NUMERIC / (j.annees_dans_le_poste_actuel + 1)), 4) AS stabilite_manageriale,

        -- 4. Surcharge et usure personnelle : heures sup (0/1) * (5 - satisfaction équilibre pro/perso)
        (CASE WHEN j.heure_supplementaires = 'Oui' THEN 1 ELSE 0 END)
            * (5 - j.satisfaction_employee_equilibre_pro_perso) AS usure_heures_sup,

        -- 5. Pression salariale de charge : heures sup / ln(1 + revenu_mensuel)
        ROUND(
            (CASE WHEN j.heure_supplementaires = 'Oui' THEN 1 ELSE 0 END)::NUMERIC
            / LN(1 + j.revenu_mensuel)::NUMERIC,
            4
        ) AS ratio_heures_sup_salaire,

        -- 6. Poste à risque (Top 5 des postes à fort turnover identifiés en EDA)
        CASE
            WHEN j.poste IN (
                'Représentant Commercial',
                'Consultant',
                'Ressources Humaines',
                'Cadre Commercial',
                'Assistant de Direction'
            ) THEN 1
            ELSE 0
        END AS poste_a_risque,

        -- 7. Fatigue logistique domicile-travail (déplacements fréquents * distance)
        (CASE WHEN j.frequence_deplacement IN ('Frequent', 'Fréquent') THEN 1 ELSE 0 END)
            * j.distance_domicile_travail AS pression_trajet,

        -- 8. Absence d'ancrage financier (aucune participation au PEE)
        CASE WHEN j.nombre_participation_pee = 0 THEN 1 ELSE 0 END AS sans_pee,

        -- 9. Nombre de dimensions professionnelles jugées insatisfaisantes (note <= 2 sur 4)
        (
            (CASE WHEN j.satisfaction_employee_environnement <= 2 THEN 1 ELSE 0 END) +
            (CASE WHEN j.satisfaction_employee_nature_travail <= 2 THEN 1 ELSE 0 END) +
            (CASE WHEN j.satisfaction_employee_equipe <= 2 THEN 1 ELSE 0 END) +
            (CASE WHEN j.satisfaction_employee_equilibre_pro_perso <= 2 THEN 1 ELSE 0 END)
        ) AS nb_insatisfactions
    FROM df_jointure AS j
    LEFT JOIN medianes_echelon AS me
        ON j.niveau_hierarchique_poste = me.niveau_hierarchique_poste
    LEFT JOIN medianes_promotion AS mp
        ON j.annees_dans_l_entreprise = mp.annees_dans_l_entreprise
)

-- Affichage des 20 premières lignes du dataset final prêt pour le ML / la BI RH
-- (Note RGPD : on exclut 'genre' de la vue analytique finale)
SELECT
    id_employee,
    a_quitte_l_entreprise,
    age,
    revenu_mensuel,
    statut_marital,
    departement,
    poste,
    nombre_experiences_precedentes,
    annee_experience_totale,
    annees_dans_l_entreprise,
    annees_dans_le_poste_actuel,
    satisfaction_employee_environnement,
    note_evaluation_precedente,
    niveau_hierarchique_poste,
    satisfaction_employee_nature_travail,
    satisfaction_employee_equipe,
    satisfaction_employee_equilibre_pro_perso,
    note_evaluation_actuelle,
    heure_supplementaires,
    augmentation_salaire_precedente_pct,
    nombre_participation_pee,
    nb_formations_suivies,
    distance_domicile_travail,
    niveau_education,
    domaine_etude,
    frequence_deplacement,
    annees_depuis_la_derniere_promotion,
    annees_sous_responsable_actuel,
    ratio_salaire_median_echelon,
    retard_promotion_relatif,
    stabilite_manageriale,
    usure_heures_sup,
    ratio_heures_sup_salaire,
    poste_a_risque,
    pression_trajet,
    sans_pee,
    nb_insatisfactions
FROM df_feature_engineering
ORDER BY id_employee
;


-- ----------------------------------------------------------------------------
-- REQUÊTE 2 : STATISTIQUES DESCRIPTIVES PAR CLASSE (GROUP BY)
-- Compare les salariés en poste ('Non') vs ceux ayant quitté l'entreprise ('Oui')
-- ----------------------------------------------------------------------------
WITH base_rh AS (
    SELECT
        s.id_employee,
        q.a_quitte_l_entreprise,
        s.age,
        s.revenu_mensuel,
        s.annee_experience_totale,
        s.annees_dans_l_entreprise,
        s.annees_dans_le_poste_actuel,
        e.satisfaction_employee_environnement,
        e.satisfaction_employee_nature_travail,
        e.satisfaction_employee_equipe,
        e.satisfaction_employee_equilibre_pro_perso,
        CAST(TRIM(REPLACE(e.augementation_salaire_precedente, '%', '')) AS INT) AS augmentation_salaire_pct,
        q.distance_domicile_travail,
        q.nombre_participation_pee,
        q.nb_formations_suivies,
        q.annees_depuis_la_derniere_promotion,
        q.annes_sous_responsable_actuel AS annees_sous_responsable_actuel
    FROM extrait_sirh AS s
    INNER JOIN extrait_eval AS e
        ON s.id_employee = CAST(REPLACE(e.eval_number, 'E_', '') AS INT)
    INNER JOIN extrait_sondage AS q
        ON s.id_employee = q.code_sondage
)

SELECT
    a_quitte_l_entreprise AS statut_depart,
    COUNT(*) AS effectif,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1) AS part_effectif_pct,
    ROUND(AVG(age), 1) AS age_moyen,
    ROUND(AVG(revenu_mensuel), 0) AS revenu_mensuel_moyen,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY revenu_mensuel) AS revenu_mensuel_median,
    ROUND(AVG(annee_experience_totale), 1) AS experience_totale_moyenne,
    ROUND(AVG(annees_dans_l_entreprise), 1) AS anciennete_entreprise_moyenne,
    ROUND(AVG(annees_dans_le_poste_actuel), 1) AS anciennete_poste_moyenne,
    ROUND(AVG(distance_domicile_travail), 1) AS distance_domicile_moyenne_km,
    ROUND(AVG(augmentation_salaire_pct), 1) AS augmentation_moyenne_pct,
    ROUND(AVG(satisfaction_employee_environnement), 2) AS satisf_environnement_moy,
    ROUND(AVG(satisfaction_employee_nature_travail), 2) AS satisf_travail_moy,
    ROUND(AVG(satisfaction_employee_equipe), 2) AS satisf_equipe_moy,
    ROUND(AVG(satisfaction_employee_equilibre_pro_perso), 2) AS satisf_equilibre_moy
FROM base_rh
GROUP BY a_quitte_l_entreprise
ORDER BY a_quitte_l_entreprise;