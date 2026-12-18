import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  arrayRemove,
  arrayUnion,
  doc,
  getDoc,
  setDoc,
  updateDoc,
  Timestamp,
} from 'firebase/firestore';
import { ref, uploadBytes } from 'firebase/storage';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-vynt',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
    storage: { rules: readFileSync('../storage.rules', 'utf8') },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/alice'), { uid: 'alice', username: 'alice' });
    await setDoc(doc(db, 'posts/p1'), { authorId: 'alice', caption: 'hi', likes: ['carol'] });
    await setDoc(doc(db, 'chats/c1'), { users: ['alice', 'bob'] });
    await setDoc(doc(db, 'rooms/r1'), { hostId: 'alice', name: 'r', memberIds: ['alice'], djMode: 'host', queue: [], isPlaying: false });
  });
});

const db = (uid) => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const storage = (uid) => env.authenticatedContext(uid).storage();

describe('users', () => {
  it('requires sign-in to read', async () => {
    await assertFails(getDoc(doc(db(null), 'users/alice')));
    await assertSucceeds(getDoc(doc(db('bob'), 'users/alice')));
  });
  it('only lets owners write their profile', async () => {
    await assertSucceeds(updateDoc(doc(db('alice'), 'users/alice'), { bio: 'x' }));
    await assertFails(updateDoc(doc(db('bob'), 'users/alice'), { bio: 'x' }));
  });
  it('only lets owners delete their profile', async () => {
    await assertFails(deleteDoc(doc(db('bob'), 'users/alice')));
    await assertSucceeds(deleteDoc(doc(db('alice'), 'users/alice')));
  });
});

describe('posts', () => {
  it('lets a user like and unlike with their own uid', async () => {
    await assertSucceeds(updateDoc(doc(db('bob'), 'posts/p1'), { likes: arrayUnion('bob') }));
    await assertSucceeds(updateDoc(doc(db('bob'), 'posts/p1'), { likes: arrayRemove('bob') }));
  });
  it('blocks removing other people\'s likes', async () => {
    await assertFails(updateDoc(doc(db('bob'), 'posts/p1'), { likes: arrayRemove('carol') }));
    await assertFails(updateDoc(doc(db('bob'), 'posts/p1'), { likes: [] }));
  });
  it('blocks editing someone else\'s caption', async () => {
    await assertFails(updateDoc(doc(db('bob'), 'posts/p1'), { caption: 'hacked' }));
    await assertSucceeds(updateDoc(doc(db('alice'), 'posts/p1'), { caption: 'edited' }));
  });
  it('blocks posts created with fake likes or another author', async () => {
    await assertFails(setDoc(doc(db('bob'), 'posts/p2'), { authorId: 'alice', caption: '', likes: [] }));
    await assertFails(setDoc(doc(db('bob'), 'posts/p2'), { authorId: 'bob', caption: '', likes: ['x'] }));
    await assertSucceeds(setDoc(doc(db('bob'), 'posts/p2'), { authorId: 'bob', caption: 'ok', likes: [] }));
  });
});

describe('chats', () => {
  it('only members can read and message', async () => {
    await assertSucceeds(getDoc(doc(db('bob'), 'chats/c1')));
    await assertFails(getDoc(doc(db('eve'), 'chats/c1')));
    await assertSucceeds(setDoc(doc(db('bob'), 'chats/c1/messages/m1'), { authorId: 'bob', text: 'yo' }));
    await assertFails(setDoc(doc(db('eve'), 'chats/c1/messages/m2'), { authorId: 'eve', text: 'yo' }));
  });
  it('members cannot change membership', async () => {
    await assertFails(updateDoc(doc(db('bob'), 'chats/c1'), { users: ['bob', 'eve'] }));
    await assertSucceeds(updateDoc(doc(db('bob'), 'chats/c1'), { lastMessage: { text: 'yo' } }));
  });
});

describe('follows & library', () => {
  it('only you can follow as yourself', async () => {
    await assertSucceeds(setDoc(doc(db('bob'), 'users/bob/following/alice'), { at: 1 }));
    await assertSucceeds(setDoc(doc(db('bob'), 'users/alice/followers/bob'), { at: 1 }));
    await assertFails(setDoc(doc(db('eve'), 'users/bob/following/alice'), { at: 1 }));
    await assertFails(setDoc(doc(db('eve'), 'users/alice/followers/bob'), { at: 1 }));
  });
  it('saved items are private', async () => {
    await assertSucceeds(setDoc(doc(db('bob'), 'users/bob/saved/t_1'), { kind: 'track' }));
    await assertFails(getDoc(doc(db('eve'), 'users/bob/saved/t_1')));
  });
});

describe('comment counter', () => {
  it('moves by one only', async () => {
    await assertSucceeds(updateDoc(doc(db('bob'), 'posts/p1'), { commentCount: 1 }));
    await assertFails(updateDoc(doc(db('bob'), 'posts/p1'), { commentCount: 50 }));
  });
});

describe('rooms', () => {
  it('anyone can join and leave as themselves', async () => {
    await assertSucceeds(updateDoc(doc(db('bob'), 'rooms/r1'), { memberIds: arrayUnion('bob') }));
    await assertFails(updateDoc(doc(db('bob'), 'rooms/r1'), { memberIds: arrayUnion('carol') }));
    await assertSucceeds(updateDoc(doc(db('bob'), 'rooms/r1'), { memberIds: arrayRemove('bob') }));
  });
  it('only the host controls playback in host mode', async () => {
    await updateDoc(doc(db('bob'), 'rooms/r1'), { memberIds: arrayUnion('bob') });
    await assertSucceeds(updateDoc(doc(db('alice'), 'rooms/r1'), { isPlaying: true }));
    await assertFails(updateDoc(doc(db('bob'), 'rooms/r1'), { isPlaying: false }));
    await assertFails(updateDoc(doc(db('bob'), 'rooms/r1'), { hostId: 'bob' }));
  });
  it('members can queue one song; DJs can play when everyone DJs', async () => {
    await updateDoc(doc(db('bob'), 'rooms/r1'), { memberIds: arrayUnion('bob') });
    await assertSucceeds(updateDoc(doc(db('bob'), 'rooms/r1'), { queue: [{ id: '1', title: 't' }] }));
    await assertFails(updateDoc(doc(db('eve'), 'rooms/r1'), { queue: [{ id: '1', title: 't' }, { id: '2', title: 'u' }] }));
    await updateDoc(doc(db('alice'), 'rooms/r1'), { djMode: 'everyone' });
    await assertSucceeds(updateDoc(doc(db('bob'), 'rooms/r1'), { isPlaying: true, positionMs: 0 }));
  });
  it('members can advance a finished song when the host is away', async () => {
    const setState = (secondsAgo) => env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'rooms/r1'), {
      memberIds: ['alice', 'bob'], isPlaying: true, positionMs: 0,
      track: { id: 't1', title: 'x', durationMs: 200000 },
      stateAt: Timestamp.fromMillis(Date.now() - secondsAgo * 1000),
    }));
    const advance = (uid) => updateDoc(doc(db(uid), 'rooms/r1'), { track: { id: 't2', title: 'y' }, positionMs: 0, stateAt: Timestamp.now() });
    await setState(10); // preview still playing
    await assertFails(advance('bob'));
    await setState(40); // 30s preview ended
    await assertFails(advance('eve')); // not a member
    await assertSucceeds(advance('bob'));
    await setState(40);
    await assertFails(updateDoc(doc(db('bob'), 'rooms/r1'), { djMode: 'everyone' }));
  });
  it('only members can chat, only the host can close', async () => {
    await assertFails(setDoc(doc(db('eve'), 'rooms/r1/messages/m'), { authorId: 'eve', text: 'hi' }));
    await assertSucceeds(setDoc(doc(db('alice'), 'rooms/r1/messages/m'), { authorId: 'alice', text: 'hi' }));
    await assertFails(deleteDoc(doc(db('bob'), 'rooms/r1')));
    await assertSucceeds(deleteDoc(doc(db('alice'), 'rooms/r1')));
  });
});

describe('storage', () => {
  const img = new Uint8Array([1, 2, 3]);
  it('post images go under the uploader uid', async () => {
    await assertSucceeds(uploadBytes(ref(storage('bob'), 'post_images/bob/a.jpg'), img, { contentType: 'image/jpeg' }));
    await assertFails(uploadBytes(ref(storage('bob'), 'post_images/alice/a.jpg'), img, { contentType: 'image/jpeg' }));
  });
  it('chat attachments are limited to members', async () => {
    await assertSucceeds(uploadBytes(ref(storage('bob'), 'chats/c1/images/a.jpg'), img, { contentType: 'image/jpeg' }));
    await assertFails(uploadBytes(ref(storage('eve'), 'chats/c1/images/a.jpg'), img, { contentType: 'image/jpeg' }));
  });
});
