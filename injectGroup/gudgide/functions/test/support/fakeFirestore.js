// Minimal in-memory Firestore stand-in for the partner tests: documents keyed
// by path, deep-merge `set`, `create`, `delete`, `where` equality, subcollection
// `add`, and `runTransaction`. Only what lib/partnerCrm.js and
// lib/partnerActivation.js call — not a general emulator.
const { FieldValue } = require("firebase-admin/firestore");

const DELETE = FieldValue.delete();
let counter = 0;

const isPlain = (v) =>
  v !== null && typeof v === "object" && !Array.isArray(v) && !(v instanceof Date);

function clone(value) {
  if (Array.isArray(value)) return value.map(clone);
  if (value instanceof Date) return new Date(value.getTime());
  if (isPlain(value)) {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, clone(v)]));
  }
  return value;
}

function deepMerge(target, patch) {
  const out = { ...target };
  for (const [key, value] of Object.entries(patch)) {
    if (value === DELETE) delete out[key];
    else if (isPlain(value) && isPlain(out[key])) out[key] = deepMerge(out[key], value);
    else out[key] = clone(value);
  }
  return out;
}

function createFakeDb(seed = {}) {
  const docs = new Map(Object.entries(seed).map(([path, data]) => [path, clone(data)]));

  const isChild = (parent, path) =>
    path.startsWith(`${parent}/`) && !path.slice(parent.length + 1).includes("/");

  function snapshot(path) {
    const ref = docRef(path);
    return {
      id: ref.id,
      ref,
      exists: docs.has(path),
      data: () => clone(docs.get(path)),
    };
  }

  function docRef(path) {
    return {
      id: path.split("/").pop(),
      path,
      get: async () => snapshot(path),
      set: async (data, opts) => {
        const base = opts?.merge && docs.has(path) ? docs.get(path) : {};
        docs.set(path, opts?.merge ? deepMerge(base, data) : clone(data));
      },
      create: async (data) => {
        if (docs.has(path)) {
          const err = new Error("6 ALREADY_EXISTS: document already exists");
          err.code = 6;
          throw err;
        }
        docs.set(path, clone(data));
      },
      delete: async () => {
        docs.delete(path);
      },
      collection: (name) => collectionRef(`${path}/${name}`),
    };
  }

  function collectionRef(path) {
    return {
      doc: (id) => docRef(`${path}/${id ?? `auto${(counter += 1)}`}`),
      add: async (data) => {
        const ref = docRef(`${path}/auto${(counter += 1)}`);
        docs.set(ref.path, clone(data));
        return ref;
      },
      where: (field, op, value) => {
        if (op !== "==") throw new Error(`fake where supports == only, got ${op}`);
        return {
          get: async () => ({
            docs: [...docs.keys()]
              .filter((p) => isChild(path, p) && docs.get(p)[field] === value)
              .map(snapshot),
          }),
        };
      },
    };
  }

  return {
    docs,
    collection: collectionRef,
    runTransaction: async (fn) =>
      fn({
        get: (ref) => ref.get(),
        set: (ref, data, opts) => ref.set(data, opts),
      }),
    read: (path) => (docs.has(path) ? clone(docs.get(path)) : undefined),
    activity: (partnerId) =>
      [...docs.entries()]
        .filter(([p]) => isChild(`partners/${partnerId}/activity`, p))
        .map(([, d]) => clone(d)),
  };
}

module.exports = { createFakeDb };
