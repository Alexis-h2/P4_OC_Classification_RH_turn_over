# Projet 4 Machine Learning — Classifiez automatiquement des informations

# Prédiction de l'attrition des salariés — TechNova Partners

Projet d'analyse RH et de modélisation prédictive visant à identifier les facteurs clés de départ des collaborateurs et à poser les premières briques d'industrialisation des données.

---

# Prédiction de l'Attrition des Salariés — TechNova Partners

## 1. Contexte et Objectifs du Projet
Face à un taux de démission de **16,1 %** (237 départs sur 1 470 salariés), la direction des Ressources Humaines de TechNova Partners souhaite identifier les leviers organisationnels et humains du turnover afin de déployer des actions préventives ciblées (entretiens dédiés, rééquilibrage de la charge de travail, revue salariale).

L'objectif de ce projet est de concevoir un système prédictif basé sur des algorithmes d'apprentissage automatique supervisé de classification binaire afin de :
* **Estimer le risque de départ individuel** (`a_quitte_l_entreprise`) à partir du croisement de trois sources RH hétérogènes (données SIRH, évaluations annuelles, sondage QVT).
* **Expliquer les facteurs déterminants** des prédictions grâce à une analyse d'interprétabilité locale et globale (**SHAP**).
* **Poser les premières briques d'industrialisation** en migrant le stockage, le nettoyage, les jointures et le *feature engineering* vers une base de données relationnelle **PostgreSQL**.

## 2. Démarche Méthodologique & Prévention des Fuites de Données
Le projet met en œuvre les standards de modélisation prédictive sur données tabulaires déséquilibrées :
* **Intégrité et gouvernance des données (RGPD) :** Fusion `1:1` des trois sources sur la clé pseudonymisée `id_employee` (`1 470` salariés, `0` valeur manquante). Suppression des variables constantes (`ayant_enfants`, `nombre_heures_travailless`...) et exclusion des attributs sensibles non pertinents (`genre`) afin d'éviter tout biais discriminatoire.
* **Découpage stratifié des données :** Séparation stricte initiale entre un jeu d'entraînement (**80 %**) et un jeu de test final (**20 %**, isolé et jamais vu avant l'évaluation finale) via `train_test_split(..., stratify=y)` pour préserver la proportion exacte de démissions (`16,1 %`).
* **Herméticité du préprocessing (Anti-Data Leakage) :** Utilisation systématique de la classe `Pipeline` de Scikit-Learn combinée à `ColumnTransformer`. L'ajustement des transformations (`StandardScaler`, `OneHotEncoder`) est recalculé exclusivement à l'intérieur de chaque pli lors de la validation croisée stratifiée (`StratifiedKFold(n_splits=5)`).
* **Ingénierie de variables métier (*Feature Engineering*) :** Création d'indicateurs d'interaction métier (`usure_heures_sup`, `ratio_heures_sup_salaire`, `poste_a_risque`, `pression_trajet`, `sans_pee`, `nb_insatisfactions`, `ratio_salaire_median_echelon`, `stabilite_manageriale`) et validation empirique de leur apport prédictif.
* **Métrique adaptée au déséquilibre :** Évaluation centrée sur le **score $F_1$** et calibration du seuil de décision métier (compromis Précision / Rappel), comparée à deux modèles témoins (`DummyClassifier` *most_frequent* et *stratified*).

## 3. Structure du Répertoire
```text
├── data/
│   ├── extrait_sirh.csv                                 # Données administratives et salariales brutes
│   ├── extrait_eval.csv                                 # Évaluations annuelles et heures supplémentaires brutes
│   └── extrait_sondage.csv                              # Enquête QVT et mobilité brute
├── notebooks/
│   └── Hernandez_Alexis_1_notebook_112026.ipynb         # EDA, feature engineering, modélisation et analyse SHAP
├── sql/
│   ├── 01_creation_tables_brutes.sql                    # Schéma relationnel PostgreSQL (types, clés PK/FK)
│   └── 02_nettoyage_jointure_feature.sql                # Pipeline CTE (WITH ... AS), stats GROUP BY et vue analytique + feature engineering
├── src/
│   └── prepa_industrialisation_SQL.ipynb                # Préparation à l'industrialisation Connexion PostgreSQL (SQLAlchemy)
├── pyproject.toml                                       # Gestion des dépendances Python du projet
└── README.md                                            # Documentation du projet