// Seeds the local Firebase emulators with demo users, posts and a chat so the
// app can be previewed without touching production.
//   firebase emulators:start --only auth,firestore,storage --project demo-vynt
//   node seed.mjs
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, setDoc, Timestamp } from 'firebase/firestore';

const AUTH = 'http://127.0.0.1:9099';
const PROJECT = 'demo-vynt';

const users = [
  { name: 'Iava', username: 'iava', bio: 'vinyl hunter · synthwave nights' },
  { name: 'Mara Lux', username: 'maralux', bio: 'indie / dream pop' },
  { name: 'Theo Park', username: 'theo.wav', bio: 'beats & late drives' },
  { name: 'Nina Sol', username: 'ninasol', bio: 'jazz in the morning' },
];

async function signUp(email, password) {
  const res = await fetch(
    `${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key`,
    { method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }) });
  const json = await res.json();
  if (!json.localId) throw new Error(JSON.stringify(json));
  return json.localId;
}

await fetch(`${AUTH}/emulator/v1/projects/${PROJECT}/accounts`, { method: 'DELETE' });

const env = await initializeTestEnvironment({
  projectId: PROJECT,
  firestore: { host: '127.0.0.1', port: 8080 },
});
await env.clearFirestore();

const uids = [];
for (const u of users) {
  const uid = await signUp(`${u.username.replace('.', '')}@vynt.dev`, 'password123');
  uids.push(uid);
  u.uid = uid;
}

const tracks = [
  ['Midnight City', 'M83', 'this one never gets old 🌃'],
  ['Redbone', 'Childish Gambino', 'sunday mood'],
  ['Nights', 'Frank Ocean', 'the beat switch. that’s it. that’s the post.'],
  ['Space Song', 'Beach House', 'floating'],
  ['Blinding Lights', 'The Weeknd', 'gym playlist essential'],
  ['So What', 'Miles Davis', 'coffee + this'],
];

await env.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  for (const u of users) {
    await setDoc(doc(db, 'users', u.uid), {
      uid: u.uid, email: `${u.username}@vynt.dev`, name: u.name,
      username: u.username, bio: u.bio, profileImageUrl: null,
      createdAt: Timestamp.now(),
    });
  }
  const now = Date.now();
  for (let i = 0; i < tracks.length; i++) {
    const [title, artist, caption] = tracks[i];
    const author = users[i % users.length];
    await setDoc(doc(db, 'posts', `post${i}`), {
      authorId: author.uid, caption,
      track: { id: `${1000 + i}`, title, artist, durationMs: 200000 },
      likes: uids.filter((_, j) => (i + j) % 2 === 0),
      commentCount: i % 3,
      createdAt: Timestamp.fromMillis(now - i * 3600_000),
    });
  }
  // iava follows everyone; two of them are listening right now.
  for (let j = 1; j < users.length; j++) {
    await setDoc(doc(db, `users/${uids[0]}/following/${uids[j]}`), { at: Timestamp.now() });
    await setDoc(doc(db, `users/${uids[j]}/followers/${uids[0]}`), { at: Timestamp.now() });
  }
  await setDoc(doc(db, 'users', uids[1]), { nowPlaying: { track: { id: '1', title: 'Space Song', artist: 'Beach House' }, at: Timestamp.now() } }, { merge: true });
  await setDoc(doc(db, 'users', uids[2]), { nowPlaying: { track: { id: '2', title: 'Nights', artist: 'Frank Ocean' }, at: Timestamp.now(), roomId: 'room1' } }, { merge: true });
  await setDoc(doc(db, 'rooms', 'room1'), {
    name: 'late night drive', hostId: uids[2], hostName: users[2].name, hostPhotoUrl: null,
    track: { id: '2', title: 'Nights', artist: 'Frank Ocean', durationMs: 307000 },
    isPlaying: true, positionMs: 4000, stateAt: Timestamp.now(), memberIds: [uids[2], uids[3]],
    queue: [{ id: '3', title: 'Redbone', artist: 'Childish Gambino' }], djMode: 'host', isPublic: true, fullTracks: false,
    createdAt: Timestamp.now(), lastActive: Timestamp.now(),
  });
  await setDoc(doc(db, 'chats', 'chat1'), {
    users: [uids[0], uids[1]], updatedAt: Timestamp.now(),
    lastMessage: { text: 'did you hear the new Beach House?', createdAt: now },
  });
  await setDoc(doc(db, 'chats/chat1/messages/m1'), {
    authorId: uids[1], type: 'text', text: 'did you hear the new Beach House?', createdAt: now,
  });
});

await env.cleanup();
console.log('Seeded. Log in as iava@vynt.dev / password123');
