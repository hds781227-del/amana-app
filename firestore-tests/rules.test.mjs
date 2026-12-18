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
  await db.doc('catalogue/prix').set(JSON.parse(fs.readFileSync(process.env.PRIX || '/tmp/gen/prices.rules.json', 'utf8')));
});

const client = env.authenticatedContext('c1').firestore();
const client2 = env.authenticatedContext('c2').firestore();
const teamA = env.authenticatedContext('teamA').firestore();
const teamB = env.authenticatedContext('teamB').firestore();
const boss = env.authenticatedContext('boss').firestore();
const anon = env.unauthenticatedContext().firestore();

const profile = { nom: 'Jean Client', telephone: '+23566112233', quartier: 'Moursal', quartierId: 'q1', ville: "N'Djamena", creeLe: FV.serverTimestamp(), majLe: FV.serverTimestamp() };
// 1.7.1 : lignes avec code catalogue, verifiees par le serveur.
const AUTO3 = [
  { libelle: 'Auto detailing simple (Berline)', quantite: 1, prixUnitaire: 5000, code: 'auto_simple_0' },
  { libelle: 'Auto detailing intérieur (Berline)', quantite: 1, prixUnitaire: 30000, code: 'auto_interieur_0' },
  { libelle: 'Auto detailing complet (Berline)', quantite: 1, prixUnitaire: 60000, code: 'auto_complet_0' },
];
const NADIF = { categorie: 'nadif', lignes: [{ libelle: 'Nettoyage salon 6 pièces', quantite: 2, prixUnitaire: 35000, code: 'canape6' }],
  sousTotal: 70000, reductionPct: 0, reduction: 0, total: 70000 };
function order(id, extra = {}) {
  return { numero: id, clientId: 'c1', nom: 'Jean Client', telephone: '+23566112233', ville: "N'Djamena", quartier: 'Moursal', quartierId: 'q1',
    adresse: '', repere: '', position: { lat: 12.1, lng: 15.0 }, categorie: 'auto', service: 'Auto', lignes: AUTO3,
    sousTotal: 95000, reductionPct: 6, reduction: 5700, total: 89300, surDevis: false, montantDevis: null, details: {}, dateIntervention: new Date(),
    paiementMode: 'especes', montantPaye: 0, statutPaiement: 'non_paye', statut: 'nouvelle', equipe: null, agentNom: null, agentsIntervenants: [],
    observations: '', langue: 'fr', creeLe: FV.serverTimestamp(), majLe: FV.serverTimestamp(), ...extra };
}

// Commande envoyee comme l'appli : commande + journal + heure de la
// derniere commande (frein anti-rafale de 30 s, remis a zero pour les tests).
async function sendOrder(db, uid, id, data, action = 'Commande créée', reset = true) {
  if (reset) await env.withSecurityRulesDisabled(async (c) => {
    await c.firestore().doc('clients/' + uid).update({ derniereCommande: firebase.firestore.FieldValue.delete() });
  });
  const b = db.batch();
  b.set(db.doc('commandes/' + id), data);
  b.set(db.doc('commandes/' + id + '/journal/creation'), { action, par: 'Jean', role: 'client', uid, le: FV.serverTimestamp() });
  b.set(db.doc('clients/' + uid), { derniereCommande: FV.serverTimestamp() }, { merge: true });
  return b.commit();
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

await t('client cree une commande + journal', assertSucceeds(sendOrder(client, 'c1', 'AN-1', order('AN-1'))));
await t('commande deja payee refusee', assertFails(client.doc('commandes/AN-2').set(order('AN-2', { montantPaye: 5000 }))));
await t('commande deja affectee refusee', assertFails(client.doc('commandes/AN-3').set(order('AN-3', { equipe: 'A', statut: 'affectee' }))));
await t('total incoherent refuse', assertFails(client.doc('commandes/AN-4').set(order('AN-4', { total: 1000 }))));
await t('reduction hors auto refusee', assertFails(sendOrder(client, 'c1', 'AN-5', order('AN-5', { ...NADIF, reductionPct: 6, reduction: 4200, total: 65800 }))));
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
await t('equipe ajoute une depense a valider', assertSucceeds(teamA.collection('depenses').add({ date: new Date(), nature: 'omo', montant: 1500, equipe: 'A', agentNom: 'Ali', uid: 'teamA', statut: 'a_valider' })));
await t('equipe ne valide pas sa propre depense', assertFails(teamA.collection('depenses').add({ date: new Date(), nature: 'omo', montant: 1500, equipe: 'A', agentNom: 'Ali', uid: 'teamA', statut: 'valide' })));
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
await t('le compte ne choisit pas une autre equipe', assertFails(teamD.doc('comptesEquipe/teamD').set({ equipe: 'A', email: 'equipe.d@tappaulamana.com', enAttente: true })));
await t('inscription sans attente refusee', assertFails(teamD.doc('comptesEquipe/teamD').set({ equipe: 'D', email: 'equipe.d@tappaulamana.com' })));
await t('le compte invite se rattache (en attente)', assertSucceeds(teamD.doc('comptesEquipe/teamD').set({ equipe: 'D', email: 'equipe.d@tappaulamana.com', enAttente: true })));
await t('compte en attente : pas d acces equipe', assertFails(teamD.collection('commandes').where('equipe', '==', 'D').get()));
await t('compte en attente ne se valide pas seul', assertFails(teamD.doc('comptesEquipe/teamD').update({ enAttente: false })));
await t('direction valide le compte', assertSucceeds(boss.doc('comptesEquipe/teamD').update({ enAttente: false })));
await t('compte valide : acces equipe', assertSucceeds(teamD.collection('commandes').where('equipe', '==', 'D').get()));
await t('il ne change plus d equipe ensuite', assertFails(teamD.doc('comptesEquipe/teamD').set({ equipe: 'A', email: 'equipe.d@tappaulamana.com', enAttente: true })));

// --- Commandes libres : la premiere equipe qui prend l'obtient
await t('client cree une commande libre', assertSucceeds(sendOrder(client, 'c1', 'AN-L', order('AN-L', NADIF))));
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
await t('client commande un lavage auto', assertSucceeds(sendOrder(client, 'c1', 'AN-AUTO', order('AN-AUTO'))));
await t('equipe A ne prend pas l auto', assertFails(teamA.doc('commandes/AN-AUTO').update({ equipe: 'A', statut: 'acceptee', agentNom: 'Ali' })));
await t('equipe AUTO ne prend pas le NADIF', assertFails(teamAuto.doc('commandes/AN-T').update({ equipe: 'AUTO', statut: 'acceptee', agentNom: 'Issa' })));
await t('equipe AUTO prend l auto', assertSucceeds(claimBatch(teamAuto, 'AUTO', 'AN-AUTO', 'Issa')));
await t('direction invite un compte AUTO', assertSucceeds(boss.doc('invitationsEquipe/auto@tappaulamana.com').set({ equipe: 'AUTO' })));
// --- Devis estime (locaux au m2)
await t('client demande une estimation de locaux', assertSucceeds(sendOrder(client, 'c1', 'AN-LOC', order('AN-LOC', { categorie: 'nadif', surDevis: true, lignes: [{ libelle: 'Nettoyage bureau (4 m × 5 m = 20 m²)', quantite: 1, prixUnitaire: 50000, code: 'locaux', m2: 20 }], sousTotal: 50000, reductionPct: 0, reduction: 0, total: 50000 }), 'Demande de devis créée')));
await t('client ne fixe pas le montant du devis', assertFails(client.doc('commandes/AN-LOC').update({ montantDevis: 1000 })));
await t('direction confirme le montant du devis', assertSucceeds(boss.doc('commandes/AN-LOC').update({ montantDevis: 55000 })));

// --- 1.4.0 (14/12) : prise visible des autres equipes, heure de passage,
// commande sans date, positions, suppressions par la direction.
await t('client commande sans date ni heure', assertSucceeds(sendOrder(client, 'c1', 'AN-SD', order('AN-SD', { ...NADIF, dateIntervention: null, jourSouhaite: 'Demain (15/12)', heurePassage: null }))));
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
await t('client commande (absent)', assertSucceeds(sendOrder(client, 'c1', 'AN-ABS', order('AN-ABS', NADIF))));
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
await t('version des regles 1.7.2 lisible', assertSucceeds(anon.doc('reglesVersion/1.7.2').get()));
await t('ancienne version des regles refusee', assertFails(teamA.doc('reglesVersion/1.7.1').get()));
await t('personne n ecrit la version', assertFails(boss.doc('reglesVersion/1.7.2').set({ x: 1 })));
await t('equipe B ne declare pas absent avant d etre en route', assertFails(teamB.doc('commandes/AN-ABS').update({ statut: 'absent' })));
await t('equipe B en route', assertSucceeds(teamB.doc('commandes/AN-ABS').update({ statut: 'en_route' })));
await t('equipe B declare le client absent', assertSucceeds(teamB.doc('commandes/AN-ABS').update({ statut: 'absent' })));
await t('equipe B ne repasse pas en cours apres absent', assertFails(teamB.doc('commandes/AN-ABS').update({ statut: 'en_cours' })));
await t('direction reaffecte a A (remplace B)', assertSucceeds(boss.doc('commandes/AN-ABS').update({ equipe: 'A', statut: 'affectee', agentNom: null, equipesPrecedentes: FV.arrayUnion('B') })));
await t('equipe B ne voit plus la commande remplacee', assertFails(teamB.doc('commandes/AN-ABS').get()));


// --- 1.7.1 : audit de securite du 16/12
await t('commande a 0 FCFA (fausse reduction) refusee', assertFails(sendOrder(client, 'c1', 'AN-Z1', order('AN-Z1', { ...NADIF, reduction: 70000, total: 0 }))));
await t('salon a 1 FCFA refuse', assertFails(sendOrder(client, 'c1', 'AN-Z2', order('AN-Z2', { ...NADIF, lignes: [{ libelle: 'Nettoyage salon 6 pièces', quantite: 1, prixUnitaire: 1, code: 'canape6' }], sousTotal: 1, total: 1 }))));
await t('ligne sans code refusee', assertFails(sendOrder(client, 'c1', 'AN-Z3', order('AN-Z3', { ...NADIF, lignes: [{ libelle: 'X', quantite: 1, prixUnitaire: 70000 }] }))));
await t('sous-total faux refuse', assertFails(sendOrder(client, 'c1', 'AN-Z4', order('AN-Z4', { ...NADIF, sousTotal: 1000, total: 1000 }))));
await t('champ invente refuse', assertFails(sendOrder(client, 'c1', 'AN-Z5', order('AN-Z5', { ...NADIF, piege: 'x' }))));
await t('tapis : surface x tarif accepte', assertSucceeds(sendOrder(client, 'c1', 'AN-Z6', order('AN-Z6', { ...NADIF, lignes: [{ libelle: 'Nettoyage tapis léger (2.5 m × 2 m = 5 m²)', quantite: 1, prixUnitaire: 5000, code: 'tapisLeger', m2: 5 }], sousTotal: 5000, total: 5000 }))));
await t('2e commande en moins de 30 s refusee', assertFails(sendOrder(client, 'c1', 'AN-Z7', order('AN-Z7', NADIF), 'Commande créée', false)));
await t('tapis au mauvais prix refuse', assertFails(sendOrder(client, 'c1', 'AN-Z8', order('AN-Z8', { ...NADIF, lignes: [{ libelle: 'Tapis', quantite: 1, prixUnitaire: 500, code: 'tapisLeger', m2: 5 }], sousTotal: 500, total: 500 }))));
await t('auto 5 prestations = 15 %', assertSucceeds(sendOrder(client, 'c1', 'AN-Z9', order('AN-Z9', { lignes: [...AUTO3,
  { libelle: 'm', quantite: 1, prixUnitaire: 10000, code: 'auto_moteur_0' }, { libelle: 'p', quantite: 1, prixUnitaire: 15000, code: 'auto_phares_0' }],
  sousTotal: 120000, reductionPct: 15, reduction: 18000, total: 102000 }))));
await t('auto 5 prestations a 6 % refuse', assertFails(sendOrder(client, 'c1', 'AN-Z10', order('AN-Z10', { lignes: [...AUTO3,
  { libelle: 'm', quantite: 1, prixUnitaire: 10000, code: 'auto_moteur_0' }, { libelle: 'p', quantite: 1, prixUnitaire: 15000, code: 'auto_phares_0' }],
  sousTotal: 120000, reductionPct: 6, reduction: 7200, total: 112800 }))));
await t('faux journal "Direction" refuse', assertFails(client.doc('commandes/AN-1/journal/faux').set({ action: 'Paiement validé : 35000 FCFA', par: 'Direction', role: 'direction', uid: 'c1', le: FV.serverTimestamp() })));
await t('journal client apres creation refuse', assertFails(client.doc('commandes/AN-1/journal/faux2').set({ action: 'Commande créée', par: 'Jean', role: 'client', uid: 'c1', le: FV.serverTimestamp() })));
await t('13 lignes refusees', assertFails(sendOrder(client, 'c1', 'AN-13', order('AN-13', { categorie: 'nadif', lignes: Array(13).fill(NADIF.lignes[0]), sousTotal: 13 * 70000, reductionPct: 0, reduction: 0, total: 13 * 70000 }))));
await t('journal creation avec mauvais prix refuse', assertFails(sendOrder(client, 'c1', 'AN-BP', order('AN-BP', { ...NADIF, lignes: [{ ...NADIF.lignes[0], prixUnitaire: 100 }], sousTotal: 200, total: 200 }))));
await t('commande sans journal creation refusee', assertFails(client.doc('commandes/AN-NJ').set(order('AN-NJ', NADIF))));
await t('equipe ecrit son journal', assertSucceeds(teamA.doc('commandes/AN-ABS/journal/jt').set({ action: 'Statut : acceptee', par: 'Ali', role: 'equipe', uid: 'teamA', le: FV.serverTimestamp() })));
await t('equipe ne signe pas Direction', assertFails(teamB.doc('commandes/AN-ABS/journal/jt2').set({ action: 'x', par: 'Direction', role: 'direction', uid: 'teamB', le: FV.serverTimestamp() })));
await t('equipe n antidate pas la fin', assertFails(teamAuto.doc('commandes/AN-AUTO').update({ statut: 'en_route', termineeLe: new Date(2026, 0, 1) })));

// ---- 1.7.1 : notes, suivi en direct, catalogue, comptes en attente, position simulee
const note = (n, eq = 'A') => ({ note: n, equipe: eq, le: FV.serverTimestamp() });
function rate(db, id, n, extra = {}) {
  const b = db.batch();
  b.set(db.doc('avis/' + id), { note: n, commentaire: 'Très bien', revenir: false, equipe: 'A', clientId: 'c1', le: FV.serverTimestamp(), ...extra });
  b.set(db.doc('notes/' + id), note(n));
  return b.commit();
}
await t('client note une commande pas finie : refuse', assertFails(rate(client, 'AN-ABS', 5)));
await t('autre client ne note pas', assertFails(rate(client2, 'AN-1', 1, { clientId: 'c2' })));
await t('note 6 etoiles refusee', assertFails(rate(client, 'AN-1', 6)));
await t('client note la commande terminee', assertSucceeds(rate(client, 'AN-1', 4)));
await t('deuxieme note refusee', assertFails(rate(client, 'AN-1', 1)));
await t('client relit son avis', assertSucceeds(client.doc('avis/AN-1').get()));
await t('client verifie un avis absent', assertSucceeds(client.doc('avis/AN-XX').get()));
await t('equipe A voit ses etoiles', assertSucceeds(teamA.collection('notes').where('equipe', '==', 'A').get()));
await t('equipe A ne lit pas les commentaires', assertFails(teamA.doc('avis/AN-1').get()));
await t('equipe B ne voit pas les etoiles de A', assertFails(teamB.collection('notes').where('equipe', '==', 'A').get()));
await t('direction lit les avis', assertSucceeds(boss.collection('avis').get()));

await t('direction met AN-ABS en route (test)', assertSucceeds(boss.doc('commandes/AN-ABS').update({ statut: 'en_route' })));
const pos = { lat: 12.1, lng: 15.05, precision: 8, vitesse: 6.5, equipe: 'A', le: FV.serverTimestamp() };
await t('equipe A envoie sa position en direct', assertSucceeds(teamA.doc('suivi/AN-ABS').set(pos)));
await t('equipe B n envoie pas pour A', assertFails(teamB.doc('suivi/AN-ABS').set({ ...pos, equipe: 'B' })));
await t('client suit son equipe', assertSucceeds(client.doc('suivi/AN-ABS').get()));
await t('autre client ne suit pas', assertFails(client2.doc('suivi/AN-ABS').get()));
await t('pas de suivi sur une commande terminee', assertFails(teamA.doc('suivi/AN-1').set(pos)));

await t('client ne change pas le catalogue', assertFails(client.doc('catalogue/prix').set({ prix: {}, m2: {} })));
await t('direction met a jour le catalogue', assertSucceeds(boss.doc('catalogue/prix').set(JSON.parse(fs.readFileSync(process.env.PRIX || '/tmp/gen/prices.rules.json', 'utf8')))));
await t('position simulee acceptee (signalee)', assertSucceeds(teamA.doc('positionsEquipes/A').set({ lat: 12.1, lng: 15.0, precision: 5, exacte: true, simulee: true, enLigne: true, le: FV.serverTimestamp() })));

// 1.7.2 : coordonnees de l'entreprise (70/72) et offres fidelite (71).
await t('tout le monde lit les coordonnees', assertSucceeds(anon.doc('reglages/entreprise').get()));
await t('client ne change pas les coordonnees', assertFails(client.doc('reglages/entreprise').set({ adresse: 'x' })));
await t('equipe ne change pas les coordonnees', assertFails(teamA.doc('reglages/entreprise').set({ adresse: 'x' })));
await t('direction change les coordonnees', assertSucceeds(boss.doc('reglages/entreprise').set({ adresse: 'Farcha', carte: 'https://maps.app.goo.gl/x', telephones: ['+23560057978'], tiktok: 'https://www.tiktok.com/@tappaulamana', majLe: FV.serverTimestamp() })));

const ABO = (type, prix, moteur = 0) => ({ categorie: 'auto', service: 'OFFRE FIDÉLITÉ', lignes: [{ libelle: 'Offre ' + type, quantite: 1, prixUnitaire: prix, code: 'abo_' + type }],
  sousTotal: prix, reductionPct: 0, reduction: 0, total: prix, abonnement: { type, lavages: 4, moteur: type === 'premium' ? 1 : 0 }, lavagesUtilises: 1, moteurUtilise: moteur });
await t('achat offre Essentiel 15 000', assertSucceeds(sendOrder(client, 'c1', 'AB-1', order('AB-1', ABO('essentiel', 15000)))));
await t('achat offre a prix faux refuse', assertFails(sendOrder(client, 'c1', 'AB-X', order('AB-X', ABO('essentiel', 5000)))));
await t('offre avec 10 lavages refusee', assertFails(sendOrder(client, 'c1', 'AB-Y', order('AB-Y', { ...ABO('essentiel', 15000), abonnement: { type: 'essentiel', lavages: 10, moteur: 0 } }))));
await t('Essentiel avec moteur refuse', assertFails(sendOrder(client, 'c1', 'AB-Z', order('AB-Z', { ...ABO('essentiel', 15000), abonnement: { type: 'essentiel', lavages: 4, moteur: 1 } }))));
await t('achat offre Premium 25 000 (moteur plus tard)', assertSucceeds(sendOrder(client, 'c1', 'AB-P', order('AB-P', ABO('premium', 25000, 0)))));

const WASH = (code = 'abo_lavage') => ({ categorie: 'auto', service: 'OFFRE FIDÉLITÉ · lavage', lignes: [{ libelle: 'Lavage offre', quantite: 1, prixUnitaire: 0, code }],
  sousTotal: 0, reductionPct: 0, reduction: 0, total: 0 });
async function useWash(db, uid, id, aboId, code = 'abo_lavage', inc = {}) {
  await env.withSecurityRulesDisabled(async (c) => { await c.firestore().doc('clients/' + uid).update({ derniereCommande: FV.delete() }); });
  const b = db.batch();
  b.set(db.doc('commandes/' + id), order(id, { ...WASH(code), clientId: uid, abonnementId: aboId }));
  b.set(db.doc('commandes/' + id + '/journal/creation'), { action: 'Commande créée', par: 'Jean', role: 'client', uid, le: FV.serverTimestamp() });
  b.set(db.doc('clients/' + uid), { derniereCommande: FV.serverTimestamp() }, { merge: true });
  b.update(db.doc('commandes/' + aboId), { lavagesUtilises: FV.increment(1), moteurUtilise: FV.increment(code === 'abo_lavage_moteur' ? 1 : 0), dernierLavage: id, ...inc });
  return b.commit();
}
await t('lavage 2 de l offre (gratuit)', assertSucceeds(useWash(client, 'c1', 'AB-1-2', 'AB-1')));
await t('lavage 3 de l offre', assertSucceeds(useWash(client, 'c1', 'AB-1-3', 'AB-1')));
await t('lavage 4 de l offre', assertSucceeds(useWash(client, 'c1', 'AB-1-4', 'AB-1')));
await t('5e lavage refuse (compteur 4)', assertFails(useWash(client, 'c1', 'AB-1-5', 'AB-1')));
await t('moteur sur Essentiel refuse', assertFails(useWash(client, 'c1', 'AB-P-0', 'AB-1', 'abo_lavage_moteur')));
await t('lavage + moteur sur Premium', assertSucceeds(useWash(client, 'c1', 'AB-P-2', 'AB-P', 'abo_lavage_moteur')));
await t('2e moteur sur Premium refuse', assertFails(useWash(client, 'c1', 'AB-P-3', 'AB-P', 'abo_lavage_moteur')));
await t('autre client n utilise pas l offre', assertFails(useWash(client2, 'c2', 'AB-P-4', 'AB-P')));
await t('lavage gratuit sans offre refuse', assertFails(sendOrder(client, 'c1', 'AB-F', order('AB-F', WASH()))));
await t('compteur sans commande de lavage refuse', assertFails(client.doc('commandes/AB-P').update({ lavagesUtilises: 4 })));
await env.withSecurityRulesDisabled(async (c) => { await c.firestore().doc('commandes/AB-P').update({ creeLe: new Date(Date.now() - 32 * 86400000) }); });
await t('offre expiree apres 1 mois refusee', assertFails(useWash(client, 'c1', 'AB-P-5', 'AB-P')));
console.log(`\n${pass} OK, ${fail} FAIL`);
await env.cleanup();
process.exit(fail ? 1 : 0);
