// Pure validation helpers for the UI. PostgreSQL remains authoritative.
export function schoolYear(value) {
  const m=/^(\d{4})-(\d{4})$/.exec(value||'');
  return m && +m[1]>=1900 && +m[1]<=9998 && +m[2]===+m[1]+1 ? +m[1] : null;
}
export function primaryLevel(value) {
  const n=String(value||'').trim(), norm=n.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[^a-z0-9]/g,'');
  return ({cp:1,ce1:2,ce2:3,cm1:4,cm2:5,'6e':6,'6eme':6})[norm] || (/^[1-6]([^0-9]|$)/.test(n)?+n[0]:null);
}
export function validDate(value) {
  return /^\d{4}-\d{2}-\d{2}$/.test(value||'') && !Number.isNaN(Date.parse(value)) && new Date(value).toISOString().slice(0,10)===value;
}
export function enrollmentError(d, classes, initial={}, now=new Date().toISOString().slice(0,10)) {
  const year=schoolYear(d.annee_scolaire);
  if(!year) return 'Année scolaire invalide (ex. 2026-2027).';
  if(d.date_naissance && (!validDate(d.date_naissance)||d.date_naissance>now)) return 'Date de naissance invalide ou future.';
  if(d.statut==='preinscrit') {
    if(initial.statut==='inscrit') return 'Une inscription définitive ne peut pas redevenir une préinscription.';
    if(d.classe_id||d.redoublant) return 'Une préinscription ne comporte pas de classe ni de redoublement.';
    return '';
  }
  const cls=classes.find(c=>String(c.id)===String(d.classe_id)&&c.annee_scolaire===d.annee_scolaire&&!c.deleted_at);
  if(!cls) return 'Veuillez d’abord créer une classe et choisir une classe valide pour cette année.';
  if(!validDate(d.date_naissance)) return 'La date de naissance est obligatoire.';
  const level=primaryLevel(cls.niveau);
  if(!level) return 'Niveau primaire non reconnu (1 à 6, CP, CE1, CE2, CM1, CM2, 6e).';
  if(d.date_naissance>`${year-(level+5)}-12-31`) return `Âge insuffisant : ${level+5} ans au minimum au 31 décembre ${year}.`;
  if(initial.statut==='inscrit' && year<schoolYear(initial.annee_scolaire)) return 'Impossible de réinscrire dans une année antérieure.';
  const same=(initial.inscriptions||[]).some(e=>e.annee_scolaire===`${year-1}-${year}`&&primaryLevel(e.niveau)===level);
  if(!d.redoublant&&same) return 'Même niveau que l’année précédente : indiquez Redoublant.';
  if(d.redoublant && !same) return 'Redoublement : une inscription au même niveau l’année précédente est nécessaire.';
  if(String(cls.id)!==String(initial.classe_id)&&cls.effectif>=cls.capacite) return 'Cette classe est complète.';
  return '';
}
export function scheduleError(d, db, id) {
  if(!schoolYear(d.annee_scolaire)||!db.classes.some(c=>String(c.id)===String(d.class_id)&&c.annee_scolaire===d.annee_scolaire)) return 'Choisissez une classe de cette année scolaire.';
  if(!/^([01]\d|2[0-3]):[0-5]\d$/.test(d.debut)||!/^([01]\d|2[0-3]):[0-5]\d$/.test(d.fin)||d.debut>=d.fin) return 'Horaires invalides : le début doit précéder la fin.';
  if(d.room_id&&!db.rooms.some(r=>String(r.id)===String(d.room_id)&&r.disponible)) return 'Cette salle est indisponible.';
  const rows=db.schedule.filter(r=>String(r.id)!==String(id)&&r.annee_scolaire===d.annee_scolaire&&r.jour===d.jour&&r.debut<d.fin&&r.fin>d.debut);
  if(rows.some(r=>String(r.class_id)===String(d.class_id))) return 'Conflit : cette classe a déjà un cours sur ce créneau.';
  if(d.teacher_id&&rows.some(r=>String(r.teacher_id)===String(d.teacher_id))) return 'Conflit : cet enseignant a déjà un cours sur ce créneau.';
  if(d.room_id&&rows.some(r=>String(r.room_id)===String(d.room_id))) return 'Conflit : cette salle est déjà occupée.';
  return '';
}
export function paymentError(d, balances, initial={}) {
  if(!schoolYear(d.annee_scolaire)||!['1','2'].includes(String(d.semestre))) return 'Choisissez une année scolaire et un semestre.';
  const amt=Number(d.montant);
  if(!Number.isFinite(amt)||amt<=0||Math.abs(amt*1000-Math.round(amt*1000))>1e-6) return 'Montant positif avec trois décimales maximum.';
  const b=balances[d.student_id];
  if(b?.annee_scolaire===d.annee_scolaire && !initial.id){
    const period=b.semestres?.[d.semestre];
    if(period?.du==null) return 'Tarif ou inscription manquant pour cette année.';
    if(Math.round(amt*1000)>Math.round(period.reste*1000)) return 'Paiement refusé : semestre déjà payé ou montant supérieur au solde restant.';
  }
  return '';
}
