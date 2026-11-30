// Notifications internes (cloche + messagerie) et journal d'envoi.
// E-mail / push : non branchés dans cette version (voir docs) — le journal indique le canal réellement utilisé.
export async function notify(db, schoolId, userId, titre, corps, lien) {
  await db.query('INSERT INTO notifications(school_id,user_id,titre,corps,lien) VALUES($1,$2,$3,$4,$5)', [schoolId, userId, titre, corps, lien]);
}
export async function notifyMany(db, schoolId, userIds, titre, corps, lien) {
  for (const id of new Set(userIds)) { await notify(db, schoolId, id, titre, corps, lien); await logDelivery(db, schoolId, id, 'notification', titre, 'envoye', null); }
}
export async function logDelivery(db, schoolId, recipientId, canal, sujet, statut, detail) {
  await db.query('INSERT INTO delivery_log(school_id,recipient_id,canal,sujet,statut,detail) VALUES($1,$2,$3,$4,$5,$6)', [schoolId, recipientId, canal, sujet, statut, detail]);
}
export async function parentsOfStudent(db, schoolId, studentId) {
  return (await db.query(`SELECT u.id,u.email FROM student_parents sp JOIN users u ON u.id=sp.parent_id AND u.school_id=sp.school_id
    WHERE sp.school_id=$1 AND sp.student_id=$2 AND u.deleted_at IS NULL AND u.active`, [schoolId, studentId])).rows;
}
// élèves (comptes) et parents de tous les élèves d'une classe
export async function usersOfClass(db, schoolId, classId) {
  const { rows } = await db.query(`SELECT st.compte_id AS id FROM students st WHERE st.school_id=$1 AND st.classe_id=$2 AND st.deleted_at IS NULL AND st.compte_id IS NOT NULL
    UNION SELECT sp.parent_id FROM student_parents sp JOIN students st ON st.id=sp.student_id AND st.school_id=sp.school_id
    WHERE sp.school_id=$1 AND st.classe_id=$2 AND st.deleted_at IS NULL`, [schoolId, classId]);
  return rows.map(r => r.id);
}
// Solde : (grille tarifaire applicable, sinon tarif annuel de l'école) − paiements de l'année
export async function balanceOf(db, schoolId, studentId, year) {
  if(!year) year=(await db.query('SELECT annee_scolaire FROM schools WHERE id=$1',[schoolId])).rows[0].annee_scolaire;
  const enrolled=(await db.query('SELECT 1 FROM enrollments WHERE school_id=$1 AND student_id=$2 AND annee_scolaire=$3',[schoolId,studentId,year])).rowCount;
  const {rows:[r]}=await db.query('SELECT * FROM eg_semester_balance($1,$2,$3)',[schoolId,studentId,year]);
  const make=(d,p)=>{const du=enrolled?d:null,paye=Number(p||0);return {du,paye,reste:du==null?null:Math.max(0,Math.round((du-paye)*1000)/1000),statut:du==null?'Tarif ou inscription manquant':paye>=du?'Payé':paye>0?'Partiellement payé':'Non payé'};};
  const s1=make(r.du1,r.paye1),s2=make(r.du2,r.paye2);
  const total=make(s1.du==null||s2.du==null?null:s1.du+s2.du,s1.paye+s2.paye);
  if(total.du!=null){total.reste=Math.round((s1.reste+s2.reste)*1000)/1000;total.statut=total.reste===0?'Payé':total.paye>0?'Partiellement payé':'Non payé';}
  return {...total,annee_scolaire:year,semestres:{1:s1,2:s2},legacy:r.legacy};
}
