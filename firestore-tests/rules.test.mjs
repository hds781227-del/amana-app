import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import fs from 'node:fs';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';
const FV = firebase.firestore.FieldValue;

const env = await initializeTestEnvironment({
  projectId: 'demo-amana',
  firestore: { rules: fs.readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8085 },
});
let pass = 0, fail = 0;
async function t(name, p) { try { await p; pass++; console.log('OK  ', name); } catch (e) { fail++; console.log('FAIL', name, e.message?.slice(0,200)); } }

await env.withSecurityRulesDisabled(async (c) => {
  const db = c.firestore();
  await db.doc('admins/boss').set({ nom: 'Direction' });
  await db.doc('comptesEquipe/teamA').set({ equipe: 'A' });
  await db.doc('comptesEquipe/teamB').set({ equipe: 'B' });
  await db.doc('comptesEquipe/teamAuto').set({ equipe: 'AUTO' });
  await db.doc('clients/c2').set({ nom: 'Autre Client', telephone: '66000000', quartier: 'Chagoua' });
  await db.doc('equipes/A').set({ membres: ['Ali', 'Moussa'] });
});

const client = env.authenticatedContext('c1').firestore();
const client2 = env.authenticatedContext('c2').firestore();
const teamA = env.authenticatedContext('teamA').firestore();
const teamB = env.authenticatedContext('teamB').firestore();
const boss = env.authenticatedContext('boss').firestore();
const anon = env.unauthenticatedContext().firestore();

const profile = { nom: 'Jean Client', telephone: '+23566112233', quartier: 'Moursal', quartierId: 'q1', ville: "N'Djamena", creeLe: FV.serverTimestamp(), majLe: FV.serverTimestamp() };
function order(id, extra = {}) {
  return { numero: id, clientId: 'c1', nom: 'Jean Client', telephone: '+23566112233', ville: "N'Djamena", quartier: 'Moursal', quartierId: 'q1',
    adresse: '', repere: '', position: { lat: 12.1, lng: 15.0 }, categorie: 'auto', service: 'Auto', lignes: [{ libelle: 'Lavage complet', quantite: 1, prixUnitaire: 60000 }, { libelle: 'Polissage', quantite: 1, prixUnitaire: 60000 }],
    sousTotal: 120000, reductionPct: 6, reduction: 7200, total: 112800, surDevis: false, montantDevis: null, details: {}, dateIntervention: new Date(),
    paiementMode: 'especes', montantPaye: 0, statutPaiement: 'non_paye', statut: 'nouvelle', equipe: null, agentNom: null, agentsIntervenants: [],
    observations: '', langue: 'fr', creeLe: FV.serverTimestamp(), majLe: FV.serverTimestamp(), ...extra };
}


// Prise d'une commande libre telle que l'appli la fait (1.6.0 : avec occupation/{equipe}).
function claimBatch(db, team, id, agent, extra = {}) {
  const b = db.batch();
  b.update(db.doc('commandes/' + id), { equipe: team, statut: 'acceptee', agentNom: agent, prisLibre: true, ...extra });
  b.set(db.doc('occupation/' + team), { mission: id, le: FV.serverTimestamp() });
  return b.commit();
}

await t('public peut lire les quartiers', assertSucceeds(anon.collection('quartiers').get()));
await t('client ne peut pas ajouter un quartier', assertFails(client.collection('quartiers').add({ nom: 'X', ville: 'N', actif: true })));
await t('direction ajoute un quartier', assertSucceeds(boss.collection('quartiers').add({ nom: 'X', ville: 'N', actif: true })));
await t('commande refusee sans profil client', assertFails(client.doc('commandes/AN-1').set(order('AN-1'))));
await t('client cree son profil', assertSucceeds(client.doc('clients/c1').set(profile)));
await t('client ne cree pas le profil d un autre', assertFails(client.doc('clients/c3').set(profile)));
await t('client signale un quartier', assertSucceeds(client.collection('quartiersSignales').add({ nom: 'Nouveau', ville: 'N', clientId: 'c1', traite: false, creeLe: FV.serverTimestamp() })));
await t('client ne lit pas les signalements', assertFails(client.collection('quartiersSignales').get()));

const b = client.batch();
b.set(client.doc('commandes/AN-1'), order('AN-1'));
b.set(client.doc('commandes/AN-1/journal/j1'), { action: 'Commande créée', par: 'Jean', role: 'client', uid: 'c1', le: FV.serverTimestamp() });
await t('client cree une commande + journal', assertSucceeds(b.commit()));
await t('commande deja payee refusee', assertFails(client.doc('commandes/AN-2').set(order('AN-2', { montantPaye: 5000 }))));
await t('commande deja affectee refusee', assertFails(client.doc('commandes/AN-3').set(order('AN-3', { equipe: 'A', statut: 'affectee' }))));
await t('total incoherent refuse', assertFails(client.doc('commandes/AN-4').set(order('AN-4', { total: 1000 }))));
await t('reduction hors auto refusee', assertFails(client.doc('commandes/AN-5').set(order('AN-5', { categorie: 'nadif' }))));
await t('reduction 20% refusee', assertFails(client.doc('commandes/AN-6').set(order('AN-6', { reductionPct: 20 }))));
await t('commande pour un autre client refusee', assertFails(client.doc('commandes/AN-7').set(order('AN-7', { clientId: 'c2' }))));
await t('client lit sa commande', assertSucceeds(client.doc('commandes/AN-1').get()));
await t('client liste ses commandes', assertSucceeds(client.collection('commandes').where('clientId', '==', 'c1').get()));
await t('autre client ne lit pas', assertFails(client2.doc('commandes/AN-1').get()));
await t('client ne liste pas tout', assertFails(client.collection('commandes').get()));
await t('client ne modifie pas sa commande', assertFails(client.doc('commandes/AN-1').update({ statut: 'terminee' })));
await t('equipe A voit une commande libre', assertSucceeds(teamA.doc('commandes/AN-1').get()));
await t('equipes listent les commandes libres', assertSucceeds(teamB.collection('commandes').where('equipe', '==', null).get()));
await t('equipe ne s affecte pas elle-meme', assertFails(teamA.doc('commandes/AN-1').update({ equipe: 'A', statut: 'affectee' })));
await t('direction affecte a A', assertSucceeds(boss.doc('commandes/AN-1').update({ equipe: 'A', statut: 'affectee', majLe: FV.serverTimestamp() })));
await t('equipe A liste ses missions', assertSucceeds(teamA.collection('commandes').where('equipe', '==', 'A').get()));
await t('equipe B ne voit pas la mission de A', assertFails(teamB.doc('commandes/AN-1').get()));
await t('equipe B ne liste pas les missions de A', assertFails(teamB.collection('commandes').where('equipe', '==', 'A').get()));
await t('equipe A lit les membres de A', assertSucceeds(teamA.doc('equipes/A').get()));
await t('equipe A ne lit pas les membres de B', assertFails(teamA.doc('equipes/B').get()));
await t('equipe ne saute pas a terminee', assertFails(teamA.doc('commandes/AN-1').update({ statut: 'terminee' })));
await t('equipe ne change pas le prix', assertFails(teamA.doc('commandes/AN-1').update({ total: 1 })));
await t('equipe B ne peut pas accepter', assertFails(teamB.runTransaction(async tx => { tx.update(teamB.doc('commandes/AN-1'), { statut: 'acceptee', agentNom: 'X' }); })));
await t('equipe A accepte (transaction)', assertSucceeds(teamA.runTransaction(async tx => {
  const s = await tx.get(teamA.doc('commandes/AN-1'));
  if (s.data().statut !== 'affectee') throw new Error('prise');
  tx.update(teamA.doc('commandes/AN-1'), { statut: 'acceptee', agentNom: 'Ali', accepteeLe: FV.serverTimestamp(), majLe: FV.serverTimestamp() });
  tx.set(teamA.doc('commandes/AN-1/journal/j2'), { action: 'acceptée', par: 'Ali', role: 'equipe', uid: 'teamA', le: FV.serverTimestamp() });
})));
await t('deuxieme acceptation refusee', assertFails(teamA.doc('commandes/AN-1').update({ statut: 'acceptee', agentNom: 'Moussa' })));
await t('equipe ne change pas le nom de l agent apres', assertFails(teamA.doc('commandes/AN-1').update({ agentNom: 'Moussa' })));
for (const s of ['en_route', 'arrivee', 'en_cours']) await t('equipe passe ' + s, assertSucceeds(teamA.doc('commandes/AN-1').update({ statut: s, observations: 'ok', majLe: FV.serverTimestamp() })));
await t('equipe ajoute une photo', assertSucceeds(teamA.collection('commandes/AN-1/photos').add({ type: 'avant', data: 'abc', par: 'Ali', equipe: null, le: FV.serverTimestamp() })));
await t('equipe B ne met pas de photo', assertFails(teamB.collection('commandes/AN-1/photos').add({ type: 'avant', data: 'abc', par: 'X', equipe: null, le: FV.serverTimestamp() })));
await t('equipe declare un paiement', assertSucceeds(teamA.collection('paiements').add({ commandeId: 'AN-1', numero: 'AN-1', montant: 50000, mode: 'especes', declarePar: 'Ali', equipe: 'A', uid: 'teamA', statut: 'declare', creeLe: FV.serverTimestamp() })));
await t('equipe ne declare pas un paiement valide', assertFails(teamA.collection('paiements').add({ commandeId: 'AN-1', montant: 50000, equipe: 'A', uid: 'teamA', statut: 'valide' })));
await t('equipe B ne declare pas pour A', assertFails(teamB.collection('paiements').add({ commandeId: 'AN-1', montant: 5, equipe: 'B', uid: 'teamB', statut: 'declare' })));
await t('equipe ne valide pas un paiement', assertFails(teamA.doc('commandes/AN-1').update({ montantPaye: 112800 })));
await t('equipe ajoute une depense', assertSucceeds(teamA.collection('depenses').add({ date: new Date(), nature: 'omo', montant: 1500, equipe: 'A', agentNom: 'Ali', uid: 'teamA' })));
await t('equipe ne lit pas toutes les depenses', assertFails(teamA.collection('depenses').get()));
await t('equipe lit ses depenses', assertSucceeds(teamA.collection('depenses').where('equipe', '==', 'A').get()));
await t('equipe B ne lit pas les depenses de A', assertFails(teamB.collection('depenses').where('equipe', '==', 'A').get()));
await t('client ne lit pas les paiements', assertFails(client.collection('paiements').get()));
await t('equipe termine avec agents', assertSucceeds(teamA.doc('commandes/AN-1').update({ statut: 'terminee', termineeLe: FV.serverTimestamp(), agentsIntervenants: ['Ali', 'Moussa'], majLe: FV.serverTimestamp() })));
await t('equipe ne modifie plus apres terminee', assertFails(teamA.doc('commandes/AN-1').update({ observations: 'x' })));
await t('direction lit tout', assertSucceeds(boss.collection('commandes').orderBy('creeLe', 'desc').get()));
await t('direction lit les paiements a valider', assertSucceeds(boss.collection('paiements').where('statut', '==', 'declare').get()));
await t('direction met a jour le paiement', assertSucceeds(boss.doc('commandes/AN-1').update({ montantPaye: 50000, statutPaiement: 'partiel' })));
await t('direction liste les clients', assertSucceeds(boss.collection('clients').get()));
await t('client ne liste pas les clients', assertFails(client.collection('clients').get()));
await t('equipe A ne supprime pas une commande (1)', assertFails(teamA.doc('commandes/AN-1').delete()));
await t('direction rattache un compte equipe', assertSucceeds(boss.doc('comptesEquipe/teamC').set({ equipe: 'C', email: '' })));
await t('equipe ne se rattache pas', assertFails(teamA.doc('comptesEquipe/teamA').set({ equipe: 'B' })));
await t('personne ne se fait admin', assertFails(client.doc('admins/c1').set({ x: 1 })));
await t('client lit les autres services', assertSucceeds(client.collection('services').get()));
await t('client ne cree pas de service', assertFails(client.collection('services').add({ nom: 'x' })));
await t('direction cree un service', assertSucceeds(boss.collection('services').add({ nom: 'x', disponible: true })));
await t('client lit son role (admins/c1 absent)', assertSucceeds(client.doc('admins/c1').get()));
await t('client lit son role (comptesEquipe/c1)', assertSucceeds(client.doc('comptesEquipe/c1').get()));

const teamD = env.authenticatedContext('teamD', { email: 'Equipe.D@tappaulamana.com' }).firestore();
const intrus = env.authenticatedContext('intrus', { email: 'intrus@x.com' }).firestore();
await t('equipe ne cree pas d invitation', assertFails(teamA.doc('invitationsEquipe/equipe.d@tappaulamana.com').set({ equipe: 'D' })));
await t('direction invite un e-mail', assertSucceeds(boss.doc('invitationsEquipe/equipe.d@tappaulamana.com').set({ equipe: 'D' })));
await t('le bon compte lit son invitation', assertSucceeds(teamD.doc('invitationsEquipe/equipe.d@tappaulamana.com').get()));
await t('un autre ne lit pas l invitation', assertFails(intrus.doc('invitationsEquipe/equipe.d@tappaulamana.com').get()));
await t('autre compte ne prend pas l invitation', assertFails(intrus.doc('comptesEquipe/intrus').set({ equipe: 'D', email: 'equipe.d@tappaulamana.com' })));
await t('le compte ne choisit pas une autre equipe', assertFails(teamD.doc('comptesEquipe/teamD').set({ equipe: 'A', email: 'equipe.d@tappaulamana.com' })));
await t('le compte invite se rattache', assertSucceeds(teamD.doc('comptesEquipe/teamD').set({ equipe: 'D', email: 'equipe.d@tappaulamana.com' })));
await t('il ne change plus d equipe ensuite', assertFails(teamD.doc('comptesEquipe/teamD').set({ equipe: 'A', email: 'equipe.d@tappaulamana.com' })));

// --- Commandes libres : la premiere equipe qui prend l'obtient
const c3 = client.batch();
c3.set(client.doc('commandes/AN-L'), order('AN-L', { categorie: 'nadif', reductionPct: 0, reduction: 0, total: 120000 }));
c3.set(client.doc('commandes/AN-L/journal/j'), { action: 'créée', par: 'Jean', role: 'client', uid: 'c1', le: FV.serverTimestamp() });
await t('client cree une commande libre', assertSucceeds(c3.commit()));
await t('equipe ne prend pas pour une autre equipe', assertFails(teamA.doc('commandes/AN-L').update({ equipe: 'B', statut: 'acceptee', agentNom: 'Ali' })));
await t('equipe ne prend pas en changeant le prix', assertFails(teamA.doc('commandes/AN-L').update({ equipe: 'A', statut: 'acceptee', agentNom: 'Ali', total: 1 })));
await t('equipe B prend la commande libre', assertSucceeds(teamB.runTransaction(async tx => {
  const s = await tx.get(teamB.doc('commandes/AN-L'));
  if (s.data().equipe !== null) throw new Error('prise');
  tx.update(teamB.doc('commandes/AN-L'), { equipe: 'B', statut: 'acceptee', agentNom: 'Brahim', prisLibre: true, accepteeLe: FV.serverTimestamp(), majLe: FV.serverTimestamp() });
  tx.set(teamB.doc('occupation/B'), { mission: 'AN-L', le: FV.serverTimestamp() });
  tx.set(teamB.doc('commandes/AN-L/journal/jb'), { action: 'prise', par: 'Brahim', role: 'equipe', uid: 'teamB', le: FV.serverTimestamp() });
})));
await t('equipe A ne peut plus la prendre', assertFails(teamA.doc('commandes/AN-L').update({ equipe: 'A', statut: 'acceptee', agentNom: 'Ali' })));
await t('equipe A ne la voit plus', assertFails(teamA.doc('commandes/AN-L').get()));
await t('equipe B la voit', assertSucceeds(teamB.doc('commandes/AN-L').get()));
// --- Commande saisie par la direction (appel telephonique)
const d1 = boss.batch();
d1.set(boss.doc('commandes/AN-T'), order('AN-T', { clientId: 'telephone', source: 'telephone', categorie: 'nadif', reductionPct: 0, reduction: 0, total: 120000 }));
d1.set(boss.doc('commandes/AN-T/journal/j'), { action: 'saisie', par: 'Direction', role: 'direction', uid: 'boss', le: FV.serverTimestamp() });
await t('direction saisit une commande telephone', assertSucceeds(d1.commit()));
await t('equipe voit la commande telephone libre', assertSucceeds(teamA.doc('commandes/AN-T').get()));
await t('equipe ne cree pas de commande', assertFails(teamA.doc('commandes/AN-X').set(order('AN-X', { clientId: 'teamA' }))));
await t('quartier : direction enregistre un point GPS', assertSucceeds(boss.collection('quartiers').add({ nom: 'Moursal', ville: 'N', actif: true, position: { lat: 12.1, lng: 15.05 } })));

// --- Equipe AUTO : seulement l'auto detailing
const teamAuto = env.authenticatedContext('teamAuto').firestore();
const c4 = client.batch();
c4.set(client.doc('commandes/AN-AUTO'), order('AN-AUTO'));
c4.set(client.doc('commandes/AN-AUTO/journal/j'), { action: 'créée', par: 'Jean', role: 'client', uid: 'c1', le: FV.serverTimestamp() });
await t('client commande un lavage auto', assertSucceeds(c4.commit()));
await t('equipe A ne prend pas l auto', assertFails(teamA.doc('commandes/AN-AUTO').update({ equipe: 'A', statut: 'acceptee', agentNom: 'Ali' })));
await t('equipe AUTO ne prend pas le NADIF', assertFails(teamAuto.doc('commandes/AN-T').update({ equipe: 'AUTO', statut: 'acceptee', agentNom: 'Issa' })));
await t('equipe AUTO prend l auto', assertSucceeds(claimBatch(teamAuto, 'AUTO', 'AN-AUTO', 'Issa')));
await t('direction invite un compte AUTO', assertSucceeds(boss.doc('invitationsEquipe/auto@tappaulamana.com').set({ equipe: 'AUTO' })));
// --- Devis estime (locaux au m2)
const c5 = client.batch();
c5.set(client.doc('commandes/AN-LOC'), order('AN-LOC', { categorie: 'nadif', surDevis: true, lignes: [{ libelle: 'Bureau 20 m2', quantite: 1, prixUnitaire: 50000 }], sousTotal: 50000, reductionPct: 0, reduction: 0, total: 50000 }));
c5.set(client.doc('commandes/AN-LOC/journal/j'), { action: 'devis', par: 'Jean', role: 'client', uid: 'c1', le: FV.serverTimestamp() });
await t('client demande une estimation de locaux', assertSucceeds(c5.commit()));
await t('client ne fixe pas le montant du devis', assertFails(client.doc('commandes/AN-LOC').update({ montantDevis: 1000 })));
await t('direction confirme le montant du devis', assertSucceeds(boss.doc('commandes/AN-LOC').update({ montantDevis: 55000 })));

// --- 1.4.0 (14/12) : prise visible des autres equipes, heure de passage,
// commande sans date, positions, suppressions par la direction.
const c6 = client.batch();
c6.set(client.doc('commandes/AN-SD'), order('AN-SD', { categorie: 'nadif', reductionPct: 0, reduction: 0, total: 120000, dateIntervention: null, jourSouhaite: 'Demain (15/12)', heurePassage: null }));
c6.set(client.doc('commandes/AN-SD/journal/j'), { action: 'créée', par: 'Jean', role: 'client', uid: 'c1', le: FV.serverTimestamp() });
await t('client commande sans date ni heure', assertSucceeds(c6.commit()));
await t('equipe A prend + trace "deja prise" (transaction)', assertSucceeds(teamA.runTransaction(async tx => {
  const r = teamA.doc('commandes/AN-SD');
  const s = await tx.get(r);
  if (s.data().equipe !== null) throw new Error('prise');
  tx.update(r, { equipe: 'A', statut: 'acceptee', agentNom: 'Ali', prisLibre: true, accepteeLe: FV.serverTimestamp(), majLe: FV.serverTimestamp() });
  tx.set(teamA.doc('occupation/A'), { mission: 'AN-SD', le: FV.serverTimestamp() });
  tx.set(teamA.doc('prises/AN-SD'), { numero: 'AN-SD', service: 'AMANA NADIF', categorie: 'nadif', quartier: 'Moursal', equipe: 'A', agentNom: 'Ali', le: FV.serverTimestamp() });
})));
await t('equipe B voit "deja prise par A"', assertSucceeds(teamB.collection('prises').get()));
await t('client ne lit pas les prises', assertFails(client.collection('prises').get()));
await t('equipe B ne fabrique pas de fausse prise', assertFails(teamB.doc('prises/AN-SD').set({ numero: 'AN-SD', service: 'x', categorie: 'nadif', quartier: 'x', equipe: 'B', agentNom: 'Z', le: FV.serverTimestamp() })));
await t('equipe B ne lit toujours pas la commande de A', assertFails(teamB.doc('commandes/AN-SD').get()));
await t('equipe A donne l heure de passage', assertSucceeds(teamA.doc('commandes/AN-SD').update({ heurePassage: '14:30', majLe: FV.serverTimestamp() })));
await t('heure de passage trop longue refusee', assertFails(teamA.doc('commandes/AN-SD').update({ heurePassage: 'x'.repeat(40) })));
await t('client voit l heure de passage', assertSucceeds(client.doc('commandes/AN-SD').get()));
await t('equipe A en route', assertSucceeds(teamA.doc('commandes/AN-SD').update({ statut: 'en_route', majLe: FV.serverTimestamp() })));
await t('equipe A liste encore sa mission en route', assertSucceeds(teamA.collection('commandes').where('equipe', '==', 'A').get()));
await t('equipe A envoie sa position', assertSucceeds(teamA.doc('positionsEquipes/A').set({ lat: 12.1, lng: 15.0, precision: 10, exacte: true, quartier: 'Moursal', distanceQuartier: 320, agent: 'Ali', enLigne: true, le: FV.serverTimestamp() })));
await t('equipe A ne se fait pas passer pour B', assertFails(teamA.doc('positionsEquipes/B').set({ lat: 12.1, lng: 15.0, enLigne: true, le: FV.serverTimestamp() })));
await t('equipe B ne voit pas la position de A', assertFails(teamB.doc('positionsEquipes/A').get()));
await t('direction voit les positions', assertSucceeds(boss.collection('positionsEquipes').get()));
await t('equipe A passe hors ligne', assertSucceeds(teamA.doc('positionsEquipes/A').update({ enLigne: false, le: FV.serverTimestamp() })));
await t('equipe ne supprime pas une commande', assertFails(teamA.doc('commandes/AN-SD').delete()));
await t('client ne supprime pas sa commande', assertFails(client.doc('commandes/AN-SD').delete()));
await t('direction supprime le journal', assertSucceeds(boss.doc('commandes/AN-SD/journal/j').delete()));
await t('direction supprime une commande', assertSucceeds(boss.doc('commandes/AN-SD').delete()));
await t('direction supprime la trace', assertSucceeds(boss.doc('prises/AN-SD').delete()));
await t('equipe ne supprime pas une depense', assertFails(teamA.collection('depenses').doc('zz').delete()));
const payRef = boss.collection('paiements').doc('P-DEL');
await t('direction cree un paiement test', assertSucceeds(payRef.set({ commandeId: 'AN-1', montant: 1000, statut: 'declare', equipe: 'A' })));
await t('equipe ne supprime pas un paiement', assertFails(teamA.doc('paiements/P-DEL').delete()));
await t('direction supprime un paiement', assertSucceeds(payRef.delete()));
await t('direction supprime une position', assertSucceeds(boss.doc('positionsEquipes/A').delete()));

// --- 1.5.0 : client absent, remplacement par la direction
const c7 = client.batch();
c7.set(client.doc('commandes/AN-ABS'), order('AN-ABS', { categorie: 'nadif', reductionPct: 0, reduction: 0, total: 120000 }));
c7.set(client.doc('commandes/AN-ABS/journal/j'), { action: 'créée', par: 'Jean', role: 'client', uid: 'c1', le: FV.serverTimestamp() });
await t('client commande (absent)', assertSucceeds(c7.commit()));
// 1.6.0 : une mission a la fois, verifie par le serveur.
await t('equipe B occupee (AN-L) ne prend pas une 2e commande', assertFails(claimBatch(teamB, 'B', 'AN-ABS', 'Zara')));
await t('prise sans noter l occupation refusee', assertFails(teamB.doc('commandes/AN-ABS').update({ equipe: 'B', statut: 'acceptee', agentNom: 'Zara', prisLibre: true })));
await t('equipe B ne fausse pas son occupation', assertFails(teamB.doc('occupation/B').set({ mission: 'AN-1', le: FV.serverTimestamp() })));
await t('equipe A ne lit pas l occupation de B', assertFails(teamA.doc('occupation/B').get()));
await t('equipe B lit son occupation', assertSucceeds(teamB.doc('occupation/B').get()));
await t('equipe B termine AN-L (en route)', assertSucceeds(teamB.doc('commandes/AN-L').update({ statut: 'en_route' })));
await t('equipe B toujours occupee en route', assertFails(claimBatch(teamB, 'B', 'AN-ABS', 'Zara')));
await t('direction cloture AN-L', assertSucceeds(boss.doc('commandes/AN-L').update({ statut: 'terminee' })));
await t('equipe B prend la commande', assertSucceeds(claimBatch(teamB, 'B', 'AN-ABS', 'Zara')));
await t('version des regles 1.7.0 lisible', assertSucceeds(anon.doc('reglesVersion/1.7.0').get()));
await t('ancienne version des regles refusee', assertFails(teamA.doc('reglesVersion/1.6.0').get()));
await t('personne n ecrit la version', assertFails(boss.doc('reglesVersion/1.7.0').set({ x: 1 })));
await t('equipe B ne declare pas absent avant d etre en route', assertFails(teamB.doc('commandes/AN-ABS').update({ statut: 'absent' })));
await t('equipe B en route', assertSucceeds(teamB.doc('commandes/AN-ABS').update({ statut: 'en_route' })));
await t('equipe B declare le client absent', assertSucceeds(teamB.doc('commandes/AN-ABS').update({ statut: 'absent' })));
await t('equipe B ne repasse pas en cours apres absent', assertFails(teamB.doc('commandes/AN-ABS').update({ statut: 'en_cours' })));
await t('direction reaffecte a A (remplace B)', assertSucceeds(boss.doc('commandes/AN-ABS').update({ equipe: 'A', statut: 'affectee', agentNom: null, equipesPrecedentes: FV.arrayUnion('B') })));
await t('equipe B ne voit plus la commande remplacee', assertFails(teamB.doc('commandes/AN-ABS').get()));

console.log(`\n${pass} OK, ${fail} FAIL`);
await env.cleanup();
process.exit(fail ? 1 : 0);
