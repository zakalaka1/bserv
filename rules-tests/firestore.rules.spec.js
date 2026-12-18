'use strict';

/**
 * Tests for `firestore.rules`.
 *
 * The payloads mirror what the app actually writes, so a rule that drifts away
 * from `lib/data/` shows up here as a failing test rather than as a permission
 * error in production.
 */

const { assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} = require('firebase/firestore');

const { newFirestoreTestEnvironment } = require('./support/emulator');

const ADMIN_UID = 'admin-uid';
const ALICE = 'alice-uid';
const BOB = 'bob-uid';

// A fixed future day keeps the timestamp literals readable and stable.
const BOOKING_DATE = Timestamp.fromDate(new Date('2030-05-01T00:00:00Z'));
const SLOT = '9:00 AM';
const SLOT_ID = 'slot-20300501-9-00-AM';
const SLOT_PATH = `bookedSlots/${SLOT_ID}`;

let testEnv;

before(async () => {
  testEnv = await newFirestoreTestEnvironment();
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

/** Admin scope: signed in with the `admin: true` custom claim. */
function adminDb() {
  return testEnv.authenticatedContext(ADMIN_UID, { admin: true }).firestore();
}

/** A customer with no custom claims. */
function userDb(uid = ALICE) {
  return testEnv.authenticatedContext(uid).firestore();
}

/** Not signed in at all. */
function anonDb() {
  return testEnv.unauthenticatedContext().firestore();
}

/**
 * Writes documents the way a trusted backend would, bypassing the rules so a
 * test can start from an arbitrary state.
 */
async function seedDocuments(documents) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const batch = writeBatch(db);
    for (const [path, data] of Object.entries(documents)) {
      batch.set(doc(db, path), data);
    }
    await batch.commit();
  });
}

/** A valid `appointments` document as written by the booking form. */
function appointmentData(uid = ALICE, overrides = {}) {
  return {
    appointmentDate: BOOKING_DATE,
    timeSlot: SLOT,
    customerName: 'Ada Lovelace',
    phone: '555-010-9999',
    phoneDigits: '5550109999',
    streetAddress: '1 Analytical Way',
    city: 'Toronto',
    postalCode: 'M5V 2T6',
    issueDescription: 'Furnace will not start.',
    serviceType: 'maintain heat',
    userId: uid,
    createdAt: serverTimestamp(),
    status: 'scheduled',
    ...overrides,
  };
}

/** A blocked-off placeholder as written by the admin availability editor. */
function blockedOffData(uid = ADMIN_UID, overrides = {}) {
  return {
    appointmentDate: BOOKING_DATE,
    timeSlot: SLOT,
    status: 'blockedoff',
    createdBy: uid,
    createdAt: serverTimestamp(),
    ...overrides,
  };
}

/**
 * Books a slot the way `createAppointment` does: the appointment and its
 * `bookedSlots` guard are written in one atomic batch.
 */
function bookSlot(db, uid, options = {}) {
  const {
    appointmentId = 'appointment-1',
    slotId = SLOT_ID,
    appointment = {},
    slot = {},
  } = options;

  const batch = writeBatch(db);
  batch.set(
    doc(db, `appointments/${appointmentId}`),
    appointmentData(uid, appointment),
  );
  batch.set(doc(db, `bookedSlots/${slotId}`), {
    appointmentDate: BOOKING_DATE,
    timeSlot: SLOT,
    appointmentId,
    ...slot,
  });
  return batch.commit();
}

/** Blocks a slot the way `updateBlockedOffTimes` does, in one batch. */
function blockSlot(db, uid, options = {}) {
  const {
    slotId = SLOT_ID,
    appointment = {},
    slot = {},
  } = options;

  const batch = writeBatch(db);
  batch.set(
    doc(db, `appointments/${slotId}`),
    blockedOffData(uid, appointment),
  );
  batch.set(doc(db, `bookedSlots/${slotId}`), {
    appointmentDate: BOOKING_DATE,
    timeSlot: SLOT,
    appointmentId: slotId,
    ...slot,
  });
  return batch.commit();
}


describe('publicContent', () => {
  const path = 'publicContent/notesAndPricing';

  function contentData(overrides = {}) {
    return {
      notes: 'Open Monday to Friday, 8am-5pm.',
      pricing: 'Diagnostic visit: $99',
      updatedAt: serverTimestamp(),
      updatedBy: ADMIN_UID,
      ...overrides,
    };
  }

  it('lets anyone read the notes and pricing document', async () => {
    await seedDocuments({ [path]: contentData() });

    await assertSucceeds(getDoc(doc(anonDb(), path)));
  });

  it('refuses to list the collection', async () => {
    await seedDocuments({ [path]: contentData() });

    await assertFails(getDocs(collection(userDb(), 'publicContent')));
    await assertFails(getDocs(collection(adminDb(), 'publicContent')));
  });

  it('lets an admin create the document', async () => {
    await assertSucceeds(setDoc(doc(adminDb(), path), contentData()));
  });

  it('lets an admin overwrite the document', async () => {
    await seedDocuments({ [path]: contentData() });

    await assertSucceeds(
      setDoc(doc(adminDb(), path), contentData({ notes: 'Summer hours.' })),
    );
  });

  it('refuses writes from customers and anonymous users', async () => {
    await assertFails(setDoc(doc(userDb(), path), contentData()));
    await assertFails(setDoc(doc(anonDb(), path), contentData()));
  });

  it('refuses writes that do not name the editor as the writer', async () => {
    await assertFails(
      setDoc(doc(adminDb(), path), contentData({ updatedBy: ALICE })),
    );
  });

  it('refuses writes with a missing or unexpected field', async () => {
    const { pricing: _omitted, ...missingPricing } = contentData();
    await assertFails(setDoc(doc(adminDb(), path), missingPricing));

    await assertFails(
      setDoc(doc(adminDb(), path), contentData({ internalCost: '$40' })),
    );
  });

  it('refuses content longer than 2000 characters', async () => {
    await assertFails(
      setDoc(doc(adminDb(), path), contentData({ notes: 'n'.repeat(2001) })),
    );
    await assertFails(
      setDoc(doc(adminDb(), path), contentData({ pricing: 'p'.repeat(2001) })),
    );
  });

  it('accepts content of exactly 2000 characters', async () => {
    await assertSucceeds(
      setDoc(doc(adminDb(), path), contentData({ notes: 'n'.repeat(2000) })),
    );
  });

  it('requires updatedAt to be the server timestamp', async () => {
    await assertFails(
      setDoc(
        doc(adminDb(), path),
        contentData({ updatedAt: Timestamp.fromDate(new Date('2020-01-01')) }),
      ),
    );
  });

  it('refuses writes to any other document in the collection', async () => {
    await assertFails(
      setDoc(doc(adminDb(), 'publicContent/other'), contentData()),
    );
  });

  it('refuses deletes, even for an admin', async () => {
    await seedDocuments({ [path]: contentData() });

    await assertFails(deleteDoc(doc(adminDb(), path)));
  });
});

describe('workNotes', () => {
  const path = 'workNotes/main';

  function notesData(overrides = {}) {
    return {
      notes: 'Replace the blower motor on Tuesday.',
      updatedAt: serverTimestamp(),
      updatedBy: ADMIN_UID,
      ...overrides,
    };
  }

  it('lets an admin read and list the notes', async () => {
    await seedDocuments({ [path]: notesData() });

    await assertSucceeds(getDoc(doc(adminDb(), path)));
    await assertSucceeds(getDocs(collection(adminDb(), 'workNotes')));
  });

  it('hides the notes from customers and anonymous users', async () => {
    await seedDocuments({ [path]: notesData() });

    await assertFails(getDoc(doc(userDb(), path)));
    await assertFails(getDocs(collection(userDb(), 'workNotes')));
    await assertFails(getDoc(doc(anonDb(), path)));
    await assertFails(getDocs(collection(anonDb(), 'workNotes')));
  });

  it('lets an admin save the notes', async () => {
    await assertSucceeds(setDoc(doc(adminDb(), path), notesData()));
  });

  it('refuses writes from customers', async () => {
    await assertFails(setDoc(doc(userDb(), path), notesData()));
  });

  it('refuses notes longer than 32000 characters', async () => {
    await assertFails(
      setDoc(doc(adminDb(), path), notesData({ notes: 'n'.repeat(32001) })),
    );
  });

  it('accepts notes of exactly 32000 characters', async () => {
    await assertSucceeds(
      setDoc(doc(adminDb(), path), notesData({ notes: 'n'.repeat(32000) })),
    );
  });

  it('refuses writes to any other document in the collection', async () => {
    await assertFails(
      setDoc(doc(adminDb(), 'workNotes/other'), notesData()),
    );
  });

  it('refuses deletes, even for an admin', async () => {
    await seedDocuments({ [path]: notesData() });

    await assertFails(deleteDoc(doc(adminDb(), path)));
  });
});

describe('todos', () => {
  const path = 'todos/item-1';

  /** A to-do as written by `addTodo`. */
  function todoData(overrides = {}) {
    return {
      text: 'Order replacement filters',
      done: false,
      createdAt: serverTimestamp(),
      createdBy: ADMIN_UID,
      ...overrides,
    };
  }

  it('lets an admin add, read, check, edit and remove an item', async () => {
    const db = adminDb();

    await assertSucceeds(setDoc(doc(db, path), todoData()));
    await assertSucceeds(getDoc(doc(db, path)));
    await assertSucceeds(getDocs(collection(db, 'todos')));

    // Checking and unchecking writes only the flag.
    await assertSucceeds(updateDoc(doc(db, path), { done: true }));
    await assertSucceeds(updateDoc(doc(db, path), { done: false }));
    // Editing writes only the text, so the item keeps its place.
    await assertSucceeds(
      updateDoc(doc(db, path), { text: 'Order filters and belts' }),
    );

    await assertSucceeds(deleteDoc(doc(db, path)));
  });

  it('hides the to-do list from customers and anonymous users', async () => {
    await seedDocuments({
      [path]: {
        text: 'Order replacement filters',
        done: false,
        createdAt: Timestamp.now(),
        createdBy: ADMIN_UID,
      },
    });

    for (const db of [userDb(), anonDb()]) {
      await assertFails(getDoc(doc(db, path)));
      await assertFails(getDocs(collection(db, 'todos')));
      await assertFails(setDoc(doc(db, 'todos/item-2'), todoData()));
      await assertFails(updateDoc(doc(db, path), { done: true }));
      await assertFails(deleteDoc(doc(db, path)));
    }
  });

  it('refuses items the app never writes', async () => {
    const db = adminDb();

    // New items are always unchecked.
    await assertFails(setDoc(doc(db, path), todoData({ done: true })));
    // The text is a non-empty string of at most 100 characters.
    await assertFails(setDoc(doc(db, path), todoData({ text: '' })));
    await assertFails(
      setDoc(doc(db, path), todoData({ text: 'n'.repeat(101) })),
    );
    // The creator is the signed-in admin.
    await assertFails(setDoc(doc(db, path), todoData({ createdBy: ALICE })));
    // No keys beyond the four the app writes.
    await assertFails(setDoc(doc(db, path), todoData({ extra: true })));
    await assertFails(
      setDoc(doc(db, path), { text: 'Missing fields', done: false }),
    );
  });

  it('refuses edits that would move or reattribute an item', async () => {
    await seedDocuments({
      [path]: {
        text: 'Order replacement filters',
        done: false,
        createdAt: Timestamp.now(),
        createdBy: ADMIN_UID,
      },
    });

    const db = adminDb();
    await assertFails(updateDoc(doc(db, path), { text: 'n'.repeat(101) }));
    await assertFails(
      updateDoc(doc(db, path), { text: 'Edited', done: true }),
    );
    await assertFails(updateDoc(doc(db, path), { createdAt: Timestamp.now() }));
    await assertFails(updateDoc(doc(db, path), { createdBy: ALICE }));
  });
});

describe('maintenanceReminders', () => {
  const path = 'maintenanceReminders/appointment-1__annual-boiler-service';

  function reminderData(overrides = {}) {
    return {
      appointmentId: 'appointment-1',
      ruleId: 'annual-boiler-service',
      ruleLabel: 'Annual boiler service',
      customerName: 'Alice Example',
      phone: '416-555-0182',
      serviceType: 'boiler install',
      completedOn: Timestamp.fromDate(new Date('2026-02-15T00:00:00Z')),
      dueOn: Timestamp.fromDate(new Date('2026-10-15T00:00:00Z')),
      message: 'Time for your annual boiler service.',
      adminNote: 'Model: Lennox EL296V',
      stopped: false,
      createdAt: serverTimestamp(),
      createdBy: ADMIN_UID,
      ...overrides,
    };
  }

  it('lets an admin create, read and list reminders', async () => {
    await assertSucceeds(setDoc(doc(adminDb(), path), reminderData()));
    await assertSucceeds(getDoc(doc(adminDb(), path)));
    await assertSucceeds(getDocs(collection(adminDb(), 'maintenanceReminders')));
  });

  it('hides reminders from customers and anonymous users', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertFails(getDoc(doc(userDb(), path)));
    await assertFails(getDocs(collection(userDb(), 'maintenanceReminders')));
    await assertFails(getDoc(doc(anonDb(), path)));
    await assertFails(getDocs(collection(anonDb(), 'maintenanceReminders')));
  });

  it('refuses creation by customers', async () => {
    await assertFails(setDoc(doc(userDb(), path), reminderData()));
  });

  it('refuses a reminder created already stopped', async () => {
    await assertFails(
      setDoc(doc(adminDb(), path), reminderData({ stopped: true })),
    );
  });

  it('refuses unknown fields', async () => {
    await assertFails(
      setDoc(doc(adminDb(), path), reminderData({ extra: 'nope' })),
    );
  });

  it('refuses messages longer than 1000 characters', async () => {
    await assertFails(
      setDoc(doc(adminDb(), path), reminderData({ message: 'n'.repeat(1001) })),
    );
  });

  it('refuses admin notes longer than 2000 characters', async () => {
    await assertFails(
      setDoc(
        doc(adminDb(), path),
        reminderData({ adminNote: 'Model: ' + 'n'.repeat(2000) }),
      ),
    );
  });

  it('lets an admin edit the message', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertSucceeds(
      updateDoc(doc(adminDb(), path), { message: 'Updated reminder.' }),
    );
  });

  it('lets an admin mark a reminder sent without moving it', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertSucceeds(
      updateDoc(doc(adminDb(), path), {
        lastAction: 'sent',
        lastActionAt: serverTimestamp(),
      }),
    );
  });

  it('lets an admin roll a sent reminder forward on a later day', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertSucceeds(
      updateDoc(doc(adminDb(), path), {
        dueOn: Timestamp.fromDate(new Date('2027-10-15T00:00:00Z')),
        lastAction: 'dismissed',
        lastActionAt: serverTimestamp(),
      }),
    );
  });

  it('lets an admin stop a reminder', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertSucceeds(
      updateDoc(doc(adminDb(), path), {
        stopped: true,
        lastAction: 'stopped',
        lastActionAt: serverTimestamp(),
      }),
    );
  });

  it('refuses updates from customers', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertFails(
      updateDoc(doc(userDb(), path), { message: 'Mine now.' }),
    );
  });

  it('refuses updating fields the reminder does not own', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertFails(
      updateDoc(doc(adminDb(), path), { phone: '416-555-9999' }),
    );
  });

  it('refuses an unknown last action', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertFails(
      updateDoc(doc(adminDb(), path), {
        lastAction: 'archived',
        lastActionAt: serverTimestamp(),
      }),
    );
  });

  it('refuses deletes, even for an admin', async () => {
    await seedDocuments({ [path]: reminderData() });

    await assertFails(deleteDoc(doc(adminDb(), path)));
  });
});

describe('appointments', () => {
  describe('booking', () => {
    it('lets a customer book a free slot', async () => {
      await assertSucceeds(bookSlot(userDb(), ALICE));
    });

    it('keeps the optional fields when they are provided', async () => {
      await assertSucceeds(
        bookSlot(userDb(), ALICE, {
          appointment: {
            userEmail: 'ada@example.com',
            photoPath: `appointment-photos/${ALICE}/appointment-1/photo.jpg`,
          },
        }),
      );
    });

    it('refuses a booking made in the name of another customer', async () => {
      await assertFails(bookSlot(userDb(), ALICE, { appointment: { userId: BOB } }));
    });

    it('refuses a booking that skips the scheduled status', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, { appointment: { status: 'completed' } }),
      );
      await assertFails(
        bookSlot(userDb(), ALICE, { appointment: { status: 'blockedoff' } }),
      );
    });

    it('refuses a booking with a missing required field', async () => {
      // Built by hand because `bookSlot` always starts from a complete draft.
      const db = userDb();
      const { serviceType: _omitted, ...withoutServiceType } = appointmentData(ALICE);
      const batch = writeBatch(db);
      batch.set(doc(db, 'appointments/missing-field'), withoutServiceType);
      batch.set(doc(db, `bookedSlots/${SLOT_ID}`), {
        appointmentDate: BOOKING_DATE,
        timeSlot: SLOT,
        appointmentId: 'missing-field',
      });

      await assertFails(batch.commit());
    });

    it('refuses a booking with an unexpected field', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, { appointment: { adminNote: 'vip' } }),
      );
    });

    it('refuses a booking with a value of the wrong type', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, {
          appointment: { appointmentDate: '2030-05-01' },
        }),
      );
      await assertFails(
        bookSlot(userDb(), ALICE, { appointment: { customerName: 42 } }),
      );
    });

    it('refuses a booking whose createdAt is not the server timestamp', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, {
          appointment: { createdAt: Timestamp.fromDate(new Date('2020-01-01')) },
        }),
      );
    });

    it('refuses a service type longer than 40 characters', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, { appointment: { serviceType: 's'.repeat(41) } }),
      );
    });

    it('refuses a booking for a blocked phone number', async () => {
      await seedDocuments({
        'blockedPhones/5550109999': {
          phone: '555-010-9999',
          blockedAt: Timestamp.now(),
          blockedBy: ADMIN_UID,
        },
      });

      await assertFails(bookSlot(userDb(), ALICE));
    });

    it('refuses a booking whose phone digits are malformed', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, {
          appointment: { phoneDigits: '555010999' },
        }),
      );
    });

    it('refuses a booked slot that points at another customer appointment', async () => {
      await assertSucceeds(
        bookSlot(userDb(BOB), BOB, { appointmentId: 'bob-appointment' }),
      );

      await assertFails(
        bookSlot(userDb(), ALICE, {
          appointmentId: 'alice-appointment',
          slotId: 'slot-20300502-1-00-PM',
          slot: { appointmentId: 'bob-appointment' },
        }),
      );
    });

    it('refuses a booked slot that disagrees with its appointment', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, { slot: { timeSlot: '1:00 PM' } }),
      );
      await assertFails(
        bookSlot(userDb(), ALICE, {
          slot: {
            appointmentDate: Timestamp.fromDate(
              new Date('2030-05-02T00:00:00Z'),
            ),
          },
        }),
      );
    });

    it('refuses a booked slot with an unexpected field', async () => {
      await assertFails(
        bookSlot(userDb(), ALICE, { slot: { userId: ALICE } }),
      );
    });

    it('refuses a second booking for a slot that is already taken', async () => {
      await assertSucceeds(bookSlot(userDb(), ALICE, { appointmentId: 'a1' }));

      await assertFails(
        bookSlot(userDb(BOB), BOB, { appointmentId: 'a2', slotId: SLOT_ID }),
      );
    });

    it('refuses a booking from an anonymous visitor', async () => {
      await assertFails(bookSlot(anonDb(), ALICE));
    });
  });

  describe('reads', () => {
    beforeEach(async () => {
      await seedDocuments({
        'appointments/alice-appointment': appointmentData(ALICE),
      });
    });

    it('lets a customer read their own appointment', async () => {
      await assertSucceeds(
        getDoc(doc(userDb(), 'appointments/alice-appointment')),
      );
    });

    it('lets a customer list their own appointments', async () => {
      await assertSucceeds(
        getDocs(
          query(
            collection(userDb(), 'appointments'),
            where('userId', '==', ALICE),
          ),
        ),
      );
    });

    it("hides one customer's appointment from another", async () => {
      await assertFails(getDoc(doc(userDb(BOB), 'appointments/alice-appointment')));
      await assertFails(
        getDocs(
          query(collection(userDb(BOB), 'appointments'), where('userId', '==', ALICE)),
        ),
      );
    });

    it('hides appointments from anonymous visitors', async () => {
      await assertFails(getDoc(doc(anonDb(), 'appointments/alice-appointment')));
    });

    it('lets an admin read and list every appointment', async () => {
      await assertSucceeds(
        getDoc(doc(adminDb(), 'appointments/alice-appointment')),
      );
      await assertSucceeds(getDocs(collection(adminDb(), 'appointments')));
    });
  });

  describe('updates by the customer', () => {
    beforeEach(async () => {
      await seedDocuments({
        'appointments/alice-appointment': appointmentData(ALICE),
      });
    });

    it('lets a customer cancel their own scheduled appointment', async () => {
      await assertSucceeds(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          status: 'cancelled',
        }),
      );
    });

    it('refuses a status the customer may not set', async () => {
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          status: 'blockedoff',
        }),
      );
    });

    it('refuses edits to an appointment that is no longer scheduled', async () => {
      await seedDocuments({
        'appointments/cancelled-appointment': appointmentData(ALICE, {
          status: 'cancelled',
        }),
      });

      await assertFails(
        updateDoc(doc(userDb(), 'appointments/cancelled-appointment'), {
          status: 'cancelled',
          customerName: 'Ada L.',
        }),
      );
    });

    it('lets a customer edit the name and the issue description', async () => {
      await assertSucceeds(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          customerName: 'Ada L.',
          issueDescription: 'Furnace rattles when it starts.',
        }),
      );
    });

    it('lets a customer edit the phone number', async () => {
      await assertSucceeds(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          phone: '416-555-0199',
          phoneDigits: '4165550199',
        }),
      );
    });

    it('refuses a phone edit in an unexpected format', async () => {
      // The stored `phone` must be the app's `999-999-9999` display form and
      // `phoneDigits` must be its ten digits.
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          phone: '4165550199',
          phoneDigits: '4165550199',
        }),
      );
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          phone: '416-555-0199',
          phoneDigits: '416555019',
        }),
      );
    });

    it('refuses a phone edit that lands on a blocked number', async () => {
      await seedDocuments({
        'blockedPhones/4165550199': {
          phone: '416-555-0199',
          blockedAt: Timestamp.now(),
          blockedBy: ADMIN_UID,
        },
      });

      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          phone: '416-555-0199',
          phoneDigits: '4165550199',
        }),
      );
    });

    it('lets a customer edit other fields while their number is blocked', async () => {
      // A block added after the booking must not freeze the rest of the row.
      await seedDocuments({
        'blockedPhones/5550109999': {
          phone: '555-010-9999',
          blockedAt: Timestamp.now(),
          blockedBy: ADMIN_UID,
        },
      });

      await assertSucceeds(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          customerName: 'Ada L.',
        }),
      );
    });

    it('refuses a name longer than 80 characters', async () => {
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          customerName: 'c'.repeat(81),
        }),
      );
    });

    it('refuses an issue description longer than 2000 characters', async () => {
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          issueDescription: 'i'.repeat(2001),
        }),
      );
    });

    it('refuses edits to the booked slot or the owner', async () => {
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          appointmentDate: Timestamp.fromDate(new Date('2030-06-01T00:00:00Z')),
        }),
      );
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          userId: BOB,
        }),
      );
    });

    it('lets a customer attach a photo once', async () => {
      await assertSucceeds(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          photoPath: `appointment-photos/${ALICE}/alice-appointment/photo.jpg`,
        }),
      );
    });

    it('refuses replacing an existing photo', async () => {
      await seedDocuments({
        'appointments/photographed': appointmentData(ALICE, {
          photoPath: `appointment-photos/${ALICE}/photographed/first.jpg`,
        }),
      });

      await assertFails(
        updateDoc(doc(userDb(), 'appointments/photographed'), {
          photoPath: `appointment-photos/${ALICE}/photographed/second.jpg`,
        }),
      );
    });

    it("refuses edits to another customer's appointment", async () => {
      await assertFails(
        updateDoc(doc(userDb(BOB), 'appointments/alice-appointment'), {
          status: 'cancelled',
        }),
      );
    });

    it('refuses writing the admin note', async () => {
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          adminNote: 'called ahead',
        }),
      );
    });

    it('refuses changing the service type', async () => {
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          serviceType: 'furnace install',
        }),
      );
    });

    it('refuses writing the reminder flag', async () => {
      await assertFails(
        updateDoc(doc(userDb(), 'appointments/alice-appointment'), {
          reminderEligible: true,
        }),
      );
    });
  });

  describe('updates by the admin', () => {
    beforeEach(async () => {
      await seedDocuments({
        'appointments/alice-appointment': appointmentData(ALICE),
      });
    });

    it('lets an admin complete the appointment', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
    });

    it('refuses turning reminders on while completing', async () => {
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
          reminderEligible: true,
        }),
      );
    });

    it('refuses a reminder flag that is not a boolean', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: 'yes',
        }),
      );
    });

    it('lets an admin clear the reminder flag when leaving completed', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: true,
        }),
      );

      // Going back to `scheduled` turns reminders off in the same write...
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'scheduled',
          reminderEligible: false,
        }),
      );

      // ...and cancelling a flagged visit clears it the same way.
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: true,
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'cancelled',
          reminderEligible: false,
        }),
      );
    });

    it('refuses a status change that keeps reminders on', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: true,
        }),
      );
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'scheduled',
        }),
      );
    });

    it('lets an admin toggle reminders on a completed visit', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: true,
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: false,
        }),
      );
    });

    it('refuses enabling reminders on a scheduled visit', async () => {
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: true,
        }),
      );
    });

    it('refuses a reminder write that also touches another field', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'completed',
        }),
      );
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          reminderEligible: true,
          adminNote: 'Customer has a dog.',
        }),
      );
    });

    it('refuses an unknown status value', async () => {
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          status: 'pending',
        }),
      );
    });

    it('lets an admin attach and clear a note', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          adminNote: 'Customer has a dog.',
        }),
      );
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          adminNote: '',
        }),
      );
    });

    it('refuses an oversized admin note', async () => {
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          adminNote: 'n'.repeat(2001),
        }),
      );
    });

    it('lets an admin correct the service type', async () => {
      await assertSucceeds(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          serviceType: 'furnace install',
        }),
      );
    });

    it('refuses an oversized service type', async () => {
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          serviceType: 's'.repeat(41),
        }),
      );
    });

    it('refuses a service type write that also touches another field', async () => {
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          serviceType: 'furnace install',
          customerName: 'Someone Else',
        }),
      );
    });

    it('refuses admin edits to customer-supplied fields', async () => {
      await assertFails(
        updateDoc(doc(adminDb(), 'appointments/alice-appointment'), {
          customerName: 'Someone Else',
        }),
      );
    });

    it('lets an admin delete an appointment', async () => {
      await assertSucceeds(
        deleteDoc(doc(adminDb(), 'appointments/alice-appointment')),
      );
    });

    it('refuses deletes from customers', async () => {
      await assertFails(
        deleteDoc(doc(userDb(), 'appointments/alice-appointment')),
      );
    });
  });

  describe('blocked-off availability', () => {
    it('lets an admin block a free slot', async () => {
      await assertSucceeds(blockSlot(adminDb(), ADMIN_UID));
    });

    it('refuses a blocked slot with an unexpected field', async () => {
      await assertFails(
        blockSlot(adminDb(), ADMIN_UID, { appointment: { customerName: 'x' } }),
      );
    });

    it('refuses a blocked slot that is missing createdAt', async () => {
      // Built by hand because `blockSlot` always starts from a complete draft.
      const db = adminDb();
      const { createdAt: _omitted, ...withoutCreatedAt } = blockedOffData(
        ADMIN_UID,
      );
      const batch = writeBatch(db);
      batch.set(doc(db, `appointments/${SLOT_ID}`), withoutCreatedAt);
      batch.set(doc(db, SLOT_PATH), {
        appointmentDate: BOOKING_DATE,
        timeSlot: SLOT,
        appointmentId: SLOT_ID,
      });

      await assertFails(batch.commit());
    });

    it('refuses blocking from a customer', async () => {
      await assertFails(blockSlot(userDb(), ALICE));
      await assertFails(blockSlot(userDb(BOB), BOB));
    });

    it('lets an admin unblock a slot', async () => {
      await assertSucceeds(blockSlot(adminDb(), ADMIN_UID));

      const db = adminDb();
      const batch = writeBatch(db);
      batch.delete(doc(db, `appointments/${SLOT_ID}`));
      batch.delete(doc(db, SLOT_PATH));
      await assertSucceeds(batch.commit());
    });
  });

  // The admin's three status actions keep the `bookedSlots` index in step: a
  // cancellation releases the time, completing the visit and blocking it off
  // keep it held, and reviving a cancellation takes it again.
  describe('slot lifecycle', () => {
    /** A booking exactly as `createAppointment` leaves it. */
    async function seedBookedAppointment({
      appointmentId = 'alice-appointment',
      uid = ALICE,
      appointment = {},
    } = {}) {
      await seedDocuments({
        [`appointments/${appointmentId}`]: appointmentData(uid, appointment),
        [SLOT_PATH]: {
          appointmentDate: BOOKING_DATE,
          timeSlot: SLOT,
          appointmentId,
        },
      });
    }

    it('lets an admin cancel a booking and release its slot', async () => {
      await seedBookedAppointment();

      const db = adminDb();
      const batch = writeBatch(db);
      batch.update(doc(db, 'appointments/alice-appointment'), {
        status: 'cancelled',
      });
      batch.delete(doc(db, SLOT_PATH));
      await assertSucceeds(batch.commit());
    });

    it('lets an admin block off a booked slot without releasing it', async () => {
      await seedBookedAppointment();

      const db = adminDb();
      const batch = writeBatch(db);
      batch.update(doc(db, 'appointments/alice-appointment'), {
        status: 'cancelled',
      });
      batch.set(doc(db, `appointments/${SLOT_ID}`), blockedOffData(ADMIN_UID));
      await assertSucceeds(batch.commit());
    });

    it('refuses holding a booked slot from a customer', async () => {
      await seedBookedAppointment();

      const db = userDb();
      const batch = writeBatch(db);
      batch.update(doc(db, 'appointments/alice-appointment'), {
        status: 'cancelled',
      });
      batch.set(doc(db, `appointments/${SLOT_ID}`), blockedOffData(ALICE));
      await assertFails(batch.commit());
    });

    it('lets an admin revive a cancellation and take the slot again', async () => {
      await seedDocuments({
        'appointments/alice-appointment': appointmentData(ALICE, {
          status: 'cancelled',
        }),
      });

      const db = adminDb();
      const batch = writeBatch(db);
      batch.update(doc(db, 'appointments/alice-appointment'), {
        status: 'scheduled',
      });
      batch.set(doc(db, SLOT_PATH), {
        appointmentDate: BOOKING_DATE,
        timeSlot: SLOT,
        appointmentId: 'alice-appointment',
      });
      await assertSucceeds(batch.commit());
    });

    it('refuses reviving a cancellation onto a slot somebody else took', async () => {
      await seedDocuments({
        'appointments/alice-appointment': appointmentData(ALICE, {
          status: 'cancelled',
        }),
      });
      // Bob booked the same time while the slot was free.
      await assertSucceeds(
        bookSlot(userDb(BOB), BOB, { appointmentId: 'bob-appointment' }),
      );

      const db = adminDb();
      const batch = writeBatch(db);
      batch.update(doc(db, 'appointments/alice-appointment'), {
        status: 'scheduled',
      });
      batch.set(doc(db, SLOT_PATH), {
        appointmentDate: BOOKING_DATE,
        timeSlot: SLOT,
        appointmentId: 'alice-appointment',
      });
      await assertFails(batch.commit());
    });

    it("refuses a customer taking a slot for somebody else's record", async () => {
      await seedDocuments({
        'appointments/alice-appointment': appointmentData(ALICE, {
          status: 'cancelled',
        }),
      });

      const db = userDb(BOB);
      const batch = writeBatch(db);
      batch.set(doc(db, SLOT_PATH), {
        appointmentDate: BOOKING_DATE,
        timeSlot: SLOT,
        appointmentId: 'alice-appointment',
      });
      await assertFails(batch.commit());
    });
  });
});

describe('bookedSlots', () => {
  async function seedBookedSlot({
    slotPath = SLOT_PATH,
    appointmentId = 'alice-appointment',
    uid = ALICE,
  } = {}) {
    await seedDocuments({
      [`appointments/${appointmentId}`]: appointmentData(uid),
      [slotPath]: {
        appointmentDate: BOOKING_DATE,
        timeSlot: SLOT,
        appointmentId,
      },
    });
  }

  it('lets any signed-in customer list the taken slots', async () => {
    await seedBookedSlot();

    await assertSucceeds(getDocs(collection(userDb(ALICE), 'bookedSlots')));
    await assertSucceeds(getDocs(collection(userDb(BOB), 'bookedSlots')));
  });

  it('hides the taken slots from anonymous visitors', async () => {
    await seedBookedSlot();

    await assertFails(getDocs(collection(anonDb(), 'bookedSlots')));
    await assertFails(getDoc(doc(anonDb(), SLOT_PATH)));
  });

  it('refuses a slot written without its appointment', async () => {
    const db = userDb();
    await assertFails(
      setDoc(doc(db, SLOT_PATH), {
        appointmentDate: BOOKING_DATE,
        timeSlot: SLOT,
        appointmentId: 'missing-appointment',
      }),
    );
  });

  it('lets a customer release their own slot', async () => {
    await seedBookedSlot();

    await assertSucceeds(deleteDoc(doc(userDb(), SLOT_PATH)));
  });

  it('refuses releasing a slot that belongs to another customer', async () => {
    await seedBookedSlot();

    await assertFails(deleteDoc(doc(userDb(BOB), SLOT_PATH)));
  });

  it('lets an admin release any slot', async () => {
    await seedBookedSlot();

    await assertSucceeds(deleteDoc(doc(adminDb(), SLOT_PATH)));
  });

  it('refuses edits to a taken slot', async () => {
    await seedBookedSlot();

    await assertFails(
      updateDoc(doc(userDb(), SLOT_PATH), { timeSlot: '1:00 PM' }),
    );
    await assertFails(
      updateDoc(doc(adminDb(), SLOT_PATH), { timeSlot: '1:00 PM' }),
    );
  });
});

describe('userSettings', () => {
  const settingsPath = (uid) => `userSettings/${uid}`;

  /** A settings document as written by `saveUserSettings`. */
  function settingsData(overrides = {}) {
    return { leftHanded: true, themeMode: 'dark', ...overrides };
  }

  it('lets a user read and write their own settings', async () => {
    const db = userDb(ALICE);

    await assertSucceeds(setDoc(doc(db, settingsPath(ALICE)), settingsData()));
    await assertSucceeds(getDoc(doc(db, settingsPath(ALICE))));
  });

  it('accepts every theme mode the app can store', async () => {
    const db = userDb(ALICE);

    for (const themeMode of ['system', 'light', 'dark']) {
      await assertSucceeds(
        setDoc(doc(db, settingsPath(ALICE)), settingsData({ themeMode })),
      );
    }
  });

  it('refuses settings the app never writes', async () => {
    const db = userDb(ALICE);

    await assertFails(
      setDoc(doc(db, settingsPath(ALICE)), settingsData({ leftHanded: 'yes' })),
    );
    await assertFails(
      setDoc(doc(db, settingsPath(ALICE)), settingsData({ themeMode: 'sepia' })),
    );
    await assertFails(
      setDoc(doc(db, settingsPath(ALICE)), settingsData({ extra: true })),
    );
    await assertFails(
      setDoc(doc(db, settingsPath(ALICE)), { leftHanded: true }),
    );
  });

  it("refuses another user's settings", async () => {
    await seedDocuments({ [settingsPath(ALICE)]: settingsData() });

    await assertFails(getDoc(doc(userDb(BOB), settingsPath(ALICE))));
    await assertFails(
      setDoc(doc(userDb(BOB), settingsPath(ALICE)), settingsData()),
    );
  });

  it('hides settings from anonymous visitors', async () => {
    await seedDocuments({ [settingsPath(ALICE)]: settingsData() });
    const db = anonDb();

    await assertFails(getDoc(doc(db, settingsPath(ALICE))));
    await assertFails(getDocs(collection(db, 'userSettings')));
    await assertFails(setDoc(doc(db, settingsPath(ALICE)), settingsData()));
  });

  it('refuses deleting a settings document', async () => {
    await seedDocuments({ [settingsPath(ALICE)]: settingsData() });

    await assertFails(deleteDoc(doc(userDb(ALICE), settingsPath(ALICE))));
    await assertFails(deleteDoc(doc(adminDb(), settingsPath(ALICE))));
  });
});

describe('blockedPhones', () => {
  const digits = '4165550100';
  const path = `blockedPhones/${digits}`;

  /** A block document as written by `blockPhone`. */
  function blockedPhoneData(overrides = {}) {
    return {
      phone: '416-555-0100',
      blockedAt: serverTimestamp(),
      blockedBy: ADMIN_UID,
      ...overrides,
    };
  }

  it('lets an admin block, read, list and lift a number', async () => {
    const db = adminDb();

    await assertSucceeds(setDoc(doc(db, path), blockedPhoneData()));
    await assertSucceeds(getDoc(doc(db, path)));
    await assertSucceeds(getDocs(collection(db, 'blockedPhones')));
    await assertSucceeds(deleteDoc(doc(db, path)));
  });

  it('lets a customer check one number but keeps the list admin-only', async () => {
    await seedDocuments({
      [path]: {
        phone: '416-555-0100',
        blockedAt: Timestamp.now(),
        blockedBy: ADMIN_UID,
      },
    });

    // The booking form checks a single number before it writes an appointment.
    await assertSucceeds(getDoc(doc(userDb(), path)));
    // Enumerating the list, or changing it, still needs an admin.
    await assertFails(getDocs(collection(userDb(), 'blockedPhones')));
    await assertFails(setDoc(doc(userDb(), path), blockedPhoneData()));
    await assertFails(deleteDoc(doc(userDb(), path)));

    const db = anonDb();
    await assertFails(getDoc(doc(db, path)));
    await assertFails(getDocs(collection(db, 'blockedPhones')));
    await assertFails(setDoc(doc(db, path), blockedPhoneData()));
  });

  it('refuses keys and fields the app never writes', async () => {
    const db = adminDb();

    // The document id must be the number's ten digits.
    await assertFails(
      setDoc(doc(db, 'blockedPhones/416-555-0100'), blockedPhoneData()),
    );
    await assertFails(
      setDoc(doc(db, 'blockedPhones/416555010'), blockedPhoneData()),
    );
    // The stored number must be in the app's display format.
    await assertFails(
      setDoc(doc(db, path), blockedPhoneData({ phone: '4165550100' })),
    );
    await assertFails(
      setDoc(doc(db, path), blockedPhoneData({ blockedBy: 'someone-else' })),
    );
    await assertFails(setDoc(doc(db, path), blockedPhoneData({ extra: true })));
    await assertFails(
      setDoc(doc(db, path), { phone: '416-555-0100', blockedBy: ADMIN_UID }),
    );
  });

  it('refuses editing a block', async () => {
    await seedDocuments({
      [path]: {
        phone: '416-555-0100',
        blockedAt: Timestamp.now(),
        blockedBy: ADMIN_UID,
      },
    });

    await assertFails(
      updateDoc(doc(adminDb(), path), { phone: '416-555-0101' }),
    );
  });
});

describe('the admin claim', () => {
  it('only accepts the boolean true value', async () => {
    const falseClaim = testEnv
      .authenticatedContext('false-admin', { admin: false })
      .firestore();
    const stringClaim = testEnv
      .authenticatedContext('string-admin', { admin: 'true' })
      .firestore();

    for (const db of [falseClaim, stringClaim]) {
      await assertFails(
        setDoc(doc(db, 'workNotes/main'), {
          notes: 'not allowed',
          updatedAt: serverTimestamp(),
          updatedBy: 'someone',
        }),
      );
    }
  });

  it('cannot be granted by writing a field into Firestore', async () => {
    // The rules read `request.auth.token.admin` only, so a document field with
    // the same name buys nothing; it is not even an allowed booking field.
    await assertFails(
      setDoc(
        doc(userDb(), 'appointments/a1'),
        appointmentData(ALICE, { admin: true }),
      ),
    );
  });
});
