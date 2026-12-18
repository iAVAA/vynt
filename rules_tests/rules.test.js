import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  arrayRemove,
  arrayUnion,
  doc,
  getDoc,
  setDoc,
  updateDoc,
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
