-- Lecture seule, sur une copie de la base 001 ou existante. Ne corrige aucune donnée.
BEGIN READ ONLY;
SELECT school_id, count(*) AS inscriptions_sans_classe FROM students WHERE statut='inscrit' AND deleted_at IS NULL AND classe_id IS NULL GROUP BY school_id;
SELECT st.school_id,count(*) AS classes_annee_incoherente FROM students st JOIN classes c ON c.id=st.classe_id AND c.school_id=st.school_id WHERE st.deleted_at IS NULL AND st.annee_scolaire<>c.annee_scolaire GROUP BY st.school_id;
SELECT school_id,count(*) AS date_naissance_manquante FROM students WHERE statut='inscrit' AND deleted_at IS NULL AND date_naissance IS NULL GROUP BY school_id;
SELECT school_id,annee_scolaire,count(*) AS paiements,sum(montant) AS total_paiements FROM payments WHERE deleted_at IS NULL GROUP BY school_id,annee_scolaire ORDER BY school_id,annee_scolaire;
SELECT a.school_id,a.annee_scolaire,count(*) AS paires_en_conflit FROM schedule a JOIN schedule b ON a.school_id=b.school_id AND a.annee_scolaire=b.annee_scolaire AND a.jour=b.jour AND a.id<b.id AND a.debut<b.fin AND a.fin>b.debut AND (a.class_id=b.class_id OR a.teacher_id=b.teacher_id OR a.room_id=b.room_id) WHERE a.deleted_at IS NULL AND b.deleted_at IS NULL GROUP BY a.school_id,a.annee_scolaire;
SELECT school_id,count(*) AS effectif FROM students WHERE deleted_at IS NULL GROUP BY school_id;
SELECT school_id,role,count(*) AS comptes FROM users WHERE deleted_at IS NULL GROUP BY school_id,role ORDER BY school_id,role;
COMMIT;
