-- Additive migration: never deletes existing pupils, receipts or accounts.
ALTER TABLE students ADD COLUMN redoublant BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE enrollments (
  school_id INT NOT NULL REFERENCES schools(id) ON DELETE CASCADE,
  student_id INT NOT NULL, class_id INT NOT NULL, annee_scolaire VARCHAR(9) NOT NULL,
  redoublant BOOLEAN NOT NULL DEFAULT FALSE, created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY(school_id,student_id,annee_scolaire),
  FOREIGN KEY(student_id,school_id) REFERENCES students(id,school_id) ON DELETE CASCADE,
  FOREIGN KEY(class_id,school_id) REFERENCES classes(id,school_id)
);
INSERT INTO enrollments(school_id,student_id,class_id,annee_scolaire)
SELECT st.school_id,st.id,st.classe_id,st.annee_scolaire FROM students st JOIN classes c ON c.id=st.classe_id AND c.school_id=st.school_id
WHERE st.statut='inscrit' AND st.classe_id IS NOT NULL AND c.annee_scolaire=st.annee_scolaire;
CREATE FUNCTION eg_year(y TEXT) RETURNS INT LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
 IF y IS NULL OR y !~ '^[0-9]{4}-[0-9]{4}$' THEN
  RAISE EXCEPTION 'Année scolaire invalide (ex. 2026-2027)' USING ERRCODE='P0001';
 END IF;
 IF substring(y,1,4)::int NOT BETWEEN 1900 AND 9998 OR substring(y,6,4)::int<>substring(y,1,4)::int+1 THEN
  RAISE EXCEPTION 'Année scolaire invalide (ex. 2026-2027)' USING ERRCODE='P0001';
 END IF;
 RETURN substring(y,1,4)::int;
END; $$;
CREATE FUNCTION eg_level(n TEXT) RETURNS INT LANGUAGE sql IMMUTABLE AS $$
 SELECT CASE regexp_replace(lower(translate(trim(n),'éèêëàâîïôùû','eeeeaaiiouu')), '[^a-z0-9]', '', 'g')
 WHEN 'cp' THEN 1 WHEN 'ce1' THEN 2 WHEN 'ce2' THEN 3 WHEN 'cm1' THEN 4 WHEN 'cm2' THEN 5 WHEN '6e' THEN 6 WHEN '6eme' THEN 6
 ELSE CASE WHEN trim(n) ~ '^[1-6]([^0-9]|$)' THEN substring(trim(n),1,1)::int ELSE NULL END END
$$;
CREATE FUNCTION eg_student_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE c classes%ROWTYPE; y INT; lvl INT; previous_level INT; n INT;
BEGIN
 IF NEW.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
 IF TG_OP='UPDATE' THEN
  IF (NEW.classe_id,NEW.annee_scolaire,NEW.statut,NEW.date_naissance,NEW.redoublant) IS NOT DISTINCT FROM (OLD.classe_id,OLD.annee_scolaire,OLD.statut,OLD.date_naissance,OLD.redoublant) THEN RETURN NEW; END IF;
  IF OLD.statut='inscrit' AND NEW.statut='preinscrit' THEN RAISE EXCEPTION 'Une inscription définitive ne peut pas redevenir une préinscription' USING ERRCODE='P0001'; END IF;
  IF OLD.statut='inscrit' AND eg_year(NEW.annee_scolaire)<eg_year(OLD.annee_scolaire) THEN RAISE EXCEPTION 'Impossible de revenir à une année antérieure' USING ERRCODE='P0001'; END IF;
 END IF;
 PERFORM 1 FROM schools WHERE id=NEW.school_id FOR UPDATE;
 y:=eg_year(NEW.annee_scolaire);
 IF NEW.date_naissance IS NOT NULL AND NEW.date_naissance>CURRENT_DATE THEN RAISE EXCEPTION 'Date de naissance future interdite' USING ERRCODE='P0001'; END IF;
 IF NEW.statut='preinscrit' THEN
  IF NEW.classe_id IS NOT NULL OR NEW.redoublant THEN RAISE EXCEPTION 'Une préinscription ne comporte pas de classe ni de redoublement' USING ERRCODE='P0001'; END IF;
  RETURN NEW;
 END IF;
 IF NEW.classe_id IS NULL THEN RAISE EXCEPTION 'Veuillez d’abord créer une classe et choisir une classe valide.' USING ERRCODE='P0001'; END IF;
 SELECT * INTO c FROM classes WHERE id=NEW.classe_id AND school_id=NEW.school_id AND deleted_at IS NULL;
 IF NOT FOUND OR c.annee_scolaire<>NEW.annee_scolaire THEN RAISE EXCEPTION 'Classe inexistante, inactive ou d’une autre année scolaire' USING ERRCODE='P0001'; END IF;
 SELECT count(*) INTO n FROM students WHERE school_id=NEW.school_id AND classe_id=NEW.classe_id AND statut='inscrit' AND deleted_at IS NULL AND id<>NEW.id;
 IF n>=c.capacite THEN RAISE EXCEPTION 'Cette classe est complète (capacité atteinte)' USING ERRCODE='P0001'; END IF;
 lvl:=eg_level(c.niveau);
 IF lvl IS NULL THEN RAISE EXCEPTION 'Niveau primaire non reconnu (1 à 6, CP, CE1, CE2, CM1, CM2, 6e)' USING ERRCODE='P0001'; END IF;
 IF NEW.date_naissance IS NULL THEN RAISE EXCEPTION 'Date de naissance obligatoire pour une inscription' USING ERRCODE='P0001'; END IF;
 IF NEW.date_naissance>make_date(y-(lvl+5),12,31) THEN RAISE EXCEPTION 'Âge insuffisant pour le niveau et l’année scolaire choisis' USING ERRCODE='P0001'; END IF;
 SELECT eg_level(cl.niveau) INTO previous_level FROM enrollments e JOIN classes cl ON cl.id=e.class_id AND cl.school_id=e.school_id
  WHERE e.school_id=NEW.school_id AND e.student_id=NEW.id AND e.annee_scolaire=(y-1)::text||'-'||y::text;
 IF NEW.redoublant THEN
  IF previous_level IS DISTINCT FROM lvl THEN RAISE EXCEPTION 'Redoublement : une inscription au même niveau l’année précédente est nécessaire' USING ERRCODE='P0001'; END IF;
 ELSIF previous_level= lvl THEN
  RAISE EXCEPTION 'Même niveau que l’année précédente : indiquez Redoublant' USING ERRCODE='P0001';
 END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_student_guard BEFORE INSERT OR UPDATE ON students FOR EACH ROW EXECUTE FUNCTION eg_student_guard();
CREATE FUNCTION eg_save_enrollment() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.deleted_at IS NULL AND NEW.statut='inscrit' AND NEW.classe_id IS NOT NULL AND EXISTS(SELECT 1 FROM classes WHERE id=NEW.classe_id AND school_id=NEW.school_id AND annee_scolaire=NEW.annee_scolaire) THEN
  INSERT INTO enrollments(school_id,student_id,class_id,annee_scolaire,redoublant) VALUES(NEW.school_id,NEW.id,NEW.classe_id,NEW.annee_scolaire,NEW.redoublant)
  ON CONFLICT(school_id,student_id,annee_scolaire) DO UPDATE SET class_id=EXCLUDED.class_id,redoublant=EXCLUDED.redoublant;
 END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_save_enrollment AFTER INSERT OR UPDATE ON students FOR EACH ROW EXECUTE FUNCTION eg_save_enrollment();
CREATE FUNCTION eg_class_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 PERFORM 1 FROM schools WHERE id=NEW.school_id FOR UPDATE;
 IF NEW.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
 PERFORM eg_year(NEW.annee_scolaire);
 IF eg_level(NEW.niveau) IS NULL THEN
  IF TG_OP='INSERT' THEN RAISE EXCEPTION 'Niveau primaire non reconnu' USING ERRCODE='P0001';
  ELSIF NEW.niveau IS DISTINCT FROM OLD.niveau THEN RAISE EXCEPTION 'Niveau primaire non reconnu' USING ERRCODE='P0001'; END IF;
 END IF;
 IF NEW.capacite<(SELECT count(*) FROM students WHERE school_id=NEW.school_id AND classe_id=NEW.id AND statut='inscrit' AND deleted_at IS NULL) THEN RAISE EXCEPTION 'Capacité inférieure au nombre d’élèves inscrits' USING ERRCODE='P0001'; END IF;
 IF TG_OP='UPDATE' THEN
  IF (NEW.niveau,NEW.annee_scolaire) IS DISTINCT FROM (OLD.niveau,OLD.annee_scolaire) AND (EXISTS(SELECT 1 FROM enrollments WHERE class_id=OLD.id AND school_id=OLD.school_id) OR EXISTS(SELECT 1 FROM schedule WHERE class_id=OLD.id AND school_id=OLD.school_id AND deleted_at IS NULL) OR EXISTS(SELECT 1 FROM teacher_assignments WHERE class_id=OLD.id AND school_id=OLD.school_id) OR EXISTS(SELECT 1 FROM homework WHERE class_id=OLD.id AND school_id=OLD.school_id AND deleted_at IS NULL)) THEN RAISE EXCEPTION 'Classe utilisée : créez une nouvelle classe pour la nouvelle année ou le nouveau niveau' USING ERRCODE='P0001'; END IF;
 END IF;
 IF NEW.enseignant_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM users WHERE id=NEW.enseignant_id AND school_id=NEW.school_id AND role='Enseignant' AND active AND deleted_at IS NULL) THEN RAISE EXCEPTION 'Enseignant invalide' USING ERRCODE='P0001'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_class_guard BEFORE INSERT OR UPDATE ON classes FOR EACH ROW EXECUTE FUNCTION eg_class_guard();
CREATE FUNCTION eg_assignment_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 PERFORM 1 FROM schools WHERE id=NEW.school_id FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM classes WHERE id=NEW.class_id AND school_id=NEW.school_id AND deleted_at IS NULL) THEN RAISE EXCEPTION 'Veuillez d’abord créer une classe valide' USING ERRCODE='P0001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM users WHERE id=NEW.teacher_id AND school_id=NEW.school_id AND role='Enseignant' AND active AND deleted_at IS NULL) THEN RAISE EXCEPTION 'Enseignant invalide' USING ERRCODE='P0001'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_assignment_guard BEFORE INSERT OR UPDATE ON teacher_assignments FOR EACH ROW EXECUTE FUNCTION eg_assignment_guard();
CREATE FUNCTION eg_schedule_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
 PERFORM 1 FROM schools WHERE id=NEW.school_id FOR UPDATE;
 PERFORM eg_year(NEW.annee_scolaire);
 IF NOT EXISTS(SELECT 1 FROM classes WHERE id=NEW.class_id AND school_id=NEW.school_id AND deleted_at IS NULL AND annee_scolaire=NEW.annee_scolaire) THEN RAISE EXCEPTION 'Classe invalide pour cette année scolaire' USING ERRCODE='P0001'; END IF;
 IF NEW.room_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM rooms WHERE id=NEW.room_id AND school_id=NEW.school_id AND disponible AND deleted_at IS NULL) THEN RAISE EXCEPTION 'Cette salle est indisponible' USING ERRCODE='P0001'; END IF;
 IF NEW.teacher_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM users WHERE id=NEW.teacher_id AND school_id=NEW.school_id AND role='Enseignant' AND active AND deleted_at IS NULL) THEN RAISE EXCEPTION 'Enseignant invalide' USING ERRCODE='P0001'; END IF;
 IF NEW.debut>=NEW.fin THEN RAISE EXCEPTION 'Horaires invalides' USING ERRCODE='P0001'; END IF;
 IF EXISTS(SELECT 1 FROM schedule WHERE school_id=NEW.school_id AND annee_scolaire=NEW.annee_scolaire AND jour=NEW.jour AND id<>NEW.id AND deleted_at IS NULL AND debut<NEW.fin AND fin>NEW.debut AND (class_id=NEW.class_id OR teacher_id=NEW.teacher_id OR room_id=NEW.room_id)) THEN RAISE EXCEPTION 'Conflit : classe, enseignant ou salle déjà occupé(e)' USING ERRCODE='P0001'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_schedule_guard BEFORE INSERT OR UPDATE ON schedule FOR EACH ROW EXECUTE FUNCTION eg_schedule_guard();
ALTER TABLE fees ADD COLUMN semestre SMALLINT CHECK(semestre IN(1,2));
ALTER TABLE payments ADD COLUMN semestre SMALLINT CHECK(semestre IN(1,2));
ALTER TABLE payments ADD COLUMN request_id TEXT;
CREATE UNIQUE INDEX eg_payment_request_uq ON payments(school_id,request_id) WHERE request_id IS NOT NULL;
CREATE TABLE school_year_tariffs(school_id INT NOT NULL REFERENCES schools(id) ON DELETE CASCADE, annee_scolaire VARCHAR(9) NOT NULL, tarif NUMERIC(10,3) NOT NULL, PRIMARY KEY(school_id,annee_scolaire));
INSERT INTO school_year_tariffs SELECT id,annee_scolaire,tarif_annuel FROM schools;
CREATE FUNCTION eg_tariff_snapshot() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 PERFORM eg_year(NEW.annee_scolaire);
 IF TG_OP='UPDATE' THEN INSERT INTO school_year_tariffs VALUES(OLD.id,OLD.annee_scolaire,OLD.tarif_annuel) ON CONFLICT DO NOTHING; END IF;
 INSERT INTO school_year_tariffs VALUES(NEW.id,NEW.annee_scolaire,NEW.tarif_annuel) ON CONFLICT(school_id,annee_scolaire) DO UPDATE SET tarif=EXCLUDED.tarif;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_tariff_snapshot AFTER INSERT OR UPDATE OF annee_scolaire,tarif_annuel ON schools FOR EACH ROW EXECUTE FUNCTION eg_tariff_snapshot();
-- Legacy payments retain NULL semester. Credit them against S1 first, then S2, after explicit semester payments.
-- No historical amounts or labels are modified.
CREATE FUNCTION eg_semester_balance(s INT, st INT, y TEXT, omit INT DEFAULT NULL)
RETURNS TABLE(du1 NUMERIC,du2 NUMERIC,paye1 NUMERIC,paye2 NUMERIC,legacy NUMERIC) LANGUAGE sql STABLE AS $$
 WITH level AS (SELECT c.niveau FROM enrollments e JOIN classes c ON c.id=e.class_id AND c.school_id=e.school_id WHERE e.school_id=s AND e.student_id=st AND e.annee_scolaire=y),
 f AS (SELECT count(*) n,coalesce(sum(montant) FILTER(WHERE semestre IS NULL),0) annual,coalesce(sum(montant) FILTER(WHERE semestre=1),0) a,coalesce(sum(montant) FILTER(WHERE semestre=2),0) b FROM fees WHERE school_id=s AND annee_scolaire=y AND deleted_at IS NULL AND (niveau IS NULL OR lower(trim(niveau))=(SELECT lower(trim(niveau)) FROM level) OR eg_level(niveau)=(SELECT eg_level(niveau) FROM level))),
 d AS (SELECT CASE WHEN n>0 THEN annual ELSE (SELECT tarif FROM school_year_tariffs WHERE school_id=s AND annee_scolaire=y) END annual,a,b FROM f),
 p AS (SELECT coalesce(sum(montant) FILTER(WHERE semestre=1),0) p1,coalesce(sum(montant) FILTER(WHERE semestre=2),0) p2,coalesce(sum(montant) FILTER(WHERE semestre IS NULL),0) l FROM payments WHERE school_id=s AND student_id=st AND annee_scolaire=y AND deleted_at IS NULL AND (omit IS NULL OR id<>omit)),
 q AS (SELECT round(annual/2,3)+a d1,annual-round(annual/2,3)+b d2,p1,p2,l FROM d CROSS JOIN p)
 SELECT d1,d2,p1+least(l,greatest(d1-p1,0)),p2+greatest(l-greatest(d1-p1,0),0),l FROM q
$$;
CREATE FUNCTION eg_payment_guard() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE b RECORD; due NUMERIC; paid NUMERIC;
BEGIN
 IF NEW.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
 IF TG_OP='UPDATE' THEN
  IF OLD.request_id IS NOT NULL AND NEW.request_id IS DISTINCT FROM OLD.request_id THEN RAISE EXCEPTION 'Identifiant de paiement immuable' USING ERRCODE='P0001'; END IF;
  IF (NEW.student_id,NEW.annee_scolaire,NEW.semestre,NEW.montant,NEW.request_id) IS NOT DISTINCT FROM (OLD.student_id,OLD.annee_scolaire,OLD.semestre,OLD.montant,OLD.request_id) THEN RETURN NEW; END IF;
  IF (NEW.student_id,NEW.annee_scolaire) IS DISTINCT FROM (OLD.student_id,OLD.annee_scolaire) THEN RAISE EXCEPTION 'Un reçu ne peut pas changer d’élève ou d’année' USING ERRCODE='P0001'; END IF;
 END IF;
 PERFORM 1 FROM schools WHERE id=NEW.school_id FOR UPDATE;
 PERFORM eg_year(NEW.annee_scolaire);
 IF NEW.semestre IS NULL THEN RAISE EXCEPTION 'Choisissez le semestre du paiement' USING ERRCODE='P0001'; END IF;
 IF TG_OP='INSERT' AND (NEW.request_id IS NULL OR length(NEW.request_id)>80 OR length(NEW.request_id)<8) THEN RAISE EXCEPTION 'Identifiant unique de paiement obligatoire' USING ERRCODE='P0001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM enrollments WHERE school_id=NEW.school_id AND student_id=NEW.student_id AND annee_scolaire=NEW.annee_scolaire) THEN RAISE EXCEPTION 'Aucune inscription pour cette année scolaire' USING ERRCODE='P0001'; END IF;
 SELECT * INTO b FROM eg_semester_balance(NEW.school_id,NEW.student_id,NEW.annee_scolaire,NEW.id);
 IF NEW.semestre=1 THEN due:=b.du1; paid:=b.paye1; ELSE due:=b.du2; paid:=b.paye2; END IF;
 IF due IS NULL THEN RAISE EXCEPTION 'Tarif historique inconnu : configurez la grille tarifaire de cette année' USING ERRCODE='P0001'; END IF;
 IF NEW.montant>due-paid THEN RAISE EXCEPTION 'Paiement refusé : semestre déjà payé ou montant supérieur au solde restant' USING ERRCODE='P0001'; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_payment_guard BEFORE INSERT OR UPDATE ON payments FOR EACH ROW EXECUTE FUNCTION eg_payment_guard();

CREATE INDEX eg_enrollments_class_idx ON enrollments(school_id,class_id,student_id);
CREATE INDEX eg_schedule_year_day_idx ON schedule(school_id,annee_scolaire,jour) WHERE deleted_at IS NULL;
CREATE INDEX eg_payments_period_idx ON payments(school_id,student_id,annee_scolaire,semestre) WHERE deleted_at IS NULL;

-- Existing absence records remain absences. A presence is explicitly recorded, never inferred.
ALTER TABLE absences ADD COLUMN etat VARCHAR(10) NOT NULL DEFAULT 'absence' CHECK(etat IN ('absence','presence'));
CREATE FUNCTION eg_attendance_guard() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 IF NEW.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
 IF TG_OP='UPDATE' THEN
  IF (NEW.student_id,NEW.date_absence,NEW.annee_scolaire,NEW.etat) IS NOT DISTINCT FROM (OLD.student_id,OLD.date_absence,OLD.annee_scolaire,OLD.etat) THEN RETURN NEW; END IF;
 END IF;
 PERFORM 1 FROM schools WHERE id=NEW.school_id FOR UPDATE;
 IF NOT EXISTS(SELECT 1 FROM enrollments WHERE school_id=NEW.school_id AND student_id=NEW.student_id AND annee_scolaire=NEW.annee_scolaire) THEN RAISE EXCEPTION 'Aucune inscription pour cette année scolaire' USING ERRCODE='P0001'; END IF;
 IF EXISTS(SELECT 1 FROM absences WHERE school_id=NEW.school_id AND student_id=NEW.student_id AND annee_scolaire=NEW.annee_scolaire AND date_absence=NEW.date_absence AND deleted_at IS NULL AND id<>NEW.id AND (etat='presence' OR NEW.etat='presence')) THEN RAISE EXCEPTION 'Conflit : une présence ou absence existe déjà à cette date' USING ERRCODE='P0001'; END IF;
 IF NEW.etat='presence' THEN NEW.justifiee:=FALSE; NEW.justification:=NULL; END IF;
 RETURN NEW;
END; $$;
CREATE TRIGGER eg_attendance_guard BEFORE INSERT OR UPDATE ON absences FOR EACH ROW EXECUTE FUNCTION eg_attendance_guard();
