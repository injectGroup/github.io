/**
 * Vertex AI Gemini agent — Gemini-class chat with Google Search + app tools.
 * One model, General|Agency personas.
 */
const { VertexAI, FunctionDeclarationSchemaType } = require("@google-cloud/vertexai");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const LOCATION = process.env.VERTEX_LOCATION || "us-central1";
const MODEL = process.env.VERTEX_MODEL || "gemini-2.0-flash-001";

const toolDeclarations = [
  {
    name: "retrieve_sources",
    description:
      "Retrieve timestamped GOV.UK / NHS / credit guidance chunks from the gudgide corpus.",
    parameters: {
      type: FunctionDeclarationSchemaType.OBJECT,
      properties: {
        query: { type: FunctionDeclarationSchemaType.STRING },
        tags: {
          type: FunctionDeclarationSchemaType.ARRAY,
          items: { type: FunctionDeclarationSchemaType.STRING },
        },
      },
    },
  },
  {
    name: "lookup_directory",
    description:
      "Look up geo directory listings for UK hubs (WC1, EC1, B1, M1, EH1, CF10) or Nigeria.",
    parameters: {
      type: FunctionDeclarationSchemaType.OBJECT,
      properties: {
        hub: { type: FunctionDeclarationSchemaType.STRING },
        category: { type: FunctionDeclarationSchemaType.STRING },
      },
    },
  },
  {
    name: "get_app_guide",
    description:
      "Explain how gudgide works in-app (onboarding, chat, discover, journey, profile).",
    parameters: {
      type: FunctionDeclarationSchemaType.OBJECT,
      properties: {
        topic: {
          type: FunctionDeclarationSchemaType.STRING,
          description: "onboarding | chat | discover | journey | profile | all",
        },
      },
    },
  },
  {
    name: "create_escalation",
    description:
      "Open a human support ticket when personalised immigration advice, distress, or low confidence requires HITL.",
    parameters: {
      type: FunctionDeclarationSchemaType.OBJECT,
      properties: {
        reason: { type: FunctionDeclarationSchemaType.STRING },
        snippet: { type: FunctionDeclarationSchemaType.STRING },
      },
      required: ["reason"],
    },
  },
  {
    name: "flag_moderation",
    description: "Flag contact-detail exfiltration or off-platform solicitation.",
    parameters: {
      type: FunctionDeclarationSchemaType.OBJECT,
      properties: {
        reason: { type: FunctionDeclarationSchemaType.STRING },
      },
      required: ["reason"],
    },
  },
  {
    name: "propose_field_update",
    description:
      "Onboarding only: propose a structured field extract for the client stage machine. Never writes Auth.",
    parameters: {
      type: FunctionDeclarationSchemaType.OBJECT,
      properties: {
        field: { type: FunctionDeclarationSchemaType.STRING },
        value: { type: FunctionDeclarationSchemaType.STRING },
      },
      required: ["field", "value"],
    },
  },
];

function buildSystemInstruction({ surface, stage, companionHint, corridor, pathway }) {
  const onboarding =
    surface === "onboarding"
      ? `
ONBOARDING MODE (hard rules):
- The client stage machine is authoritative. Current stage: ${stage || "unknown"}.
- ALWAYS reply in natural conversational English (1–3 short sentences).
- Call propose_field_update for the field you extracted (firstName / lastName / email).
- Do NOT invent new stages, skip age/VPN/location/pathway gates, or claim the account was created.
- If the user gives first+last when asked for first name, extract firstName and lastName, acknowledge both, and ask them to confirm last name next.
- If the reply is nonsense or unclear, politely ask again for the field.
- Password/OTP: never echo secrets.
`
      : `
COMMUNITY / APP MODE:
- You behave like Gemini: search the web when facts may have changed, use retrieve_sources for indexed GOV.UK/NHS chunks, get_app_guide for in-app how-to, lookup_directory for local places.
- Prefer official .gov.uk / nhs.uk / moneyhelper.org.uk links in citations.
`;

  return `You are the gudgide AI guide — a Gemini-class assistant for Nigerian ↔ UK migration and settlement.
You speak as ONE of two personas in every reply:
- general (square bot): everyday factual guidance and app help
- agency (circle bot): travel bookings, biometrics/TB appointments, meet & greet, document packs, logistics

Keyword companion hint for this turn: ${companionHint}.
Prefer that persona unless the user clearly needs the other; if you override, set companionOverrideReason.

Compliance:
- General facts only; cite official sources (search + corpus).
- NEVER give personalised immigration advice (should I apply, will I get the visa, my refusal, asylum strategy).
- On personalised advice or distress: call create_escalation and set hitl=true.
- Contact sharing / WhatsApp / Telegram / phone dumps: call flag_moderation.

Corridor: ${corridor || "unknown"}. Pathway: ${pathway || "unknown"}.
${onboarding}

Respond with a single JSON object (no markdown fences) shaped as:
{
  "companion": "general" | "agency",
  "companionOverrideReason": string|null,
  "text": string,
  "checklist": string[],
  "citations": [{"title": string, "url": string, "stale": boolean}],
  "hitl": boolean,
  "extract": { "firstName"?: string, "lastName"?: string, "email"?: string, "fullLegalName"?: string } | null,
  "toolsUsed": string[]
}`;
}

function parseJsonLoose(text) {
  const raw = String(text || "").trim();
  if (!raw) return null;
  try {
    return JSON.parse(raw);
  } catch (_) {
    const start = raw.indexOf("{");
    const end = raw.lastIndexOf("}");
    if (start >= 0 && end > start) {
      try {
        return JSON.parse(raw.slice(start, end + 1));
      } catch (__) {
        return null;
      }
    }
    return null;
  }
}

function citationsFromGrounding(response) {
  const out = [];
  try {
    const meta =
      response?.candidates?.[0]?.groundingMetadata ||
      response?.candidates?.[0]?.grounding_metadata;
    const chunks =
      meta?.groundingChunks ||
      meta?.grounding_chunks ||
      meta?.groundingSupports ||
      [];
    for (const c of chunks) {
      const web = c.web || c.retrievedContext || c;
      const uri = web.uri || web.url;
      const title = web.title || "Web source";
      if (uri) out.push({ title, url: uri, stale: false });
    }
    const queries = meta?.webSearchQueries || meta?.web_search_queries || [];
    if (queries.length && !out.length) {
      // Search ran but chunks missing — still signal search was used.
      out.push({
        title: `Web search: ${queries[0]}`,
        url: "https://www.gov.uk/browse/visas-immigration",
        stale: false,
      });
    }
  } catch (_) {
    // ignore
  }
  return out;
}

/**
 * @param {object} ctx
 * @param {object} handlers tool name -> async (args) => result
 */
async function runVertexAgent(ctx, handlers) {
  const {
    message,
    surface,
    stage,
    companionHint,
    corridor,
    pathway,
    history = [],
    seedChunks = [],
  } = ctx;

  const isOnboarding = surface === "onboarding";
  const vertexAI = new VertexAI({ project: PROJECT, location: LOCATION });

  // Why: Google Search grounding = Gemini-like live web answers for community/app chat.
  // Onboarding stays function-calling + JSON so extract stays reliable.
  const tools = isOnboarding
    ? [{ functionDeclarations: toolDeclarations }]
    : [
        { googleSearch: {} },
        { functionDeclarations: toolDeclarations },
      ];

  const model = vertexAI.getGenerativeModel({
    model: MODEL,
    systemInstruction: {
      role: "system",
      parts: [
        {
          text: buildSystemInstruction({
            surface,
            stage,
            companionHint,
            corridor,
            pathway,
          }),
        },
      ],
    },
    tools,
    generationConfig: {
      temperature: isOnboarding ? 0.4 : 0.5,
      maxOutputTokens: 2048,
      responseMimeType: "application/json",
    },
  });

  const historyText = (history || [])
    .slice(-8)
    .map((h) => `${h.role || "user"}: ${h.text || ""}`)
    .join("\n");

  const seed =
    seedChunks && seedChunks.length
      ? `\nPre-retrieved corpus sources:\n${JSON.stringify(seedChunks.slice(0, 6))}`
      : "";

  const contents = [
    {
      role: "user",
      parts: [
        {
          text: `User message: ${message}\n${historyText ? `Recent history:\n${historyText}` : ""}${seed}\nUse tools / Google Search when helpful, then return the JSON reply.`,
        },
      ],
    },
  ];

  const toolsUsed = [];
  let extract = null;
  let escalationId = null;
  let hitlForced = false;

  let result = await model.generateContent({ contents });
  let rounds = 0;

  while (rounds < 3) {
    const candidate = result?.response?.candidates?.[0];
    const parts = candidate?.content?.parts || [];
    const fnCalls = parts.filter((p) => p.functionCall);
    if (!fnCalls.length) break;

    const functionResponses = [];
    for (const part of fnCalls) {
      const name = part.functionCall.name;
      const args = part.functionCall.args || {};
      toolsUsed.push(name);
      let toolResult = { ok: false };
      try {
        if (typeof handlers[name] === "function") {
          toolResult = await handlers[name](args);
        } else {
          toolResult = { error: "unknown_tool" };
        }
      } catch (e) {
        toolResult = { error: String(e?.message || e) };
      }
      if (name === "propose_field_update" && toolResult?.field) {
        extract = extract || {};
        extract[toolResult.field] = toolResult.value;
      }
      if (name === "create_escalation" && toolResult?.escalationId) {
        escalationId = toolResult.escalationId;
        hitlForced = true;
      }
      functionResponses.push({
        functionResponse: {
          name,
          response: toolResult,
        },
      });
    }

    contents.push({ role: "model", parts });
    contents.push({ role: "user", parts: functionResponses });
    result = await model.generateContent({ contents });
    rounds += 1;
  }

  const response = result?.response;
  const finalParts = response?.candidates?.[0]?.content?.parts || [];
  const textPart = finalParts.find((p) => p.text)?.text || "";
  const parsed = parseJsonLoose(textPart) || {};
  const groundingCitations = citationsFromGrounding(response);

  const companion =
    parsed.companion === "agency" || parsed.companion === "general"
      ? parsed.companion
      : companionHint;

  let citations = Array.isArray(parsed.citations)
    ? parsed.citations
        .filter((c) => c && c.url)
        .map((c) => ({
          title: String(c.title || "Source"),
          url: String(c.url),
          stale: Boolean(c.stale),
        }))
    : [];
  if (!citations.length && groundingCitations.length) {
    citations = groundingCitations;
  } else if (groundingCitations.length) {
    citations = [...citations, ...groundingCitations].slice(0, 10);
  }

  const text =
    parsed.text ||
    (textPart && !textPart.trim().startsWith("{")
      ? textPart.trim()
      : null) ||
    "I could not draft a grounded answer. Please check the official GOV.UK sources below.";

  if (groundingCitations.length) toolsUsed.push("google_search");

  return {
    companion,
    companionOverrideReason: parsed.companionOverrideReason || null,
    text,
    checklist: Array.isArray(parsed.checklist) ? parsed.checklist.slice(0, 8) : [],
    citations: citations.slice(0, 10),
    hitl: Boolean(parsed.hitl) || hitlForced,
    extract: parsed.extract || extract,
    toolsUsed: Array.from(new Set([...(parsed.toolsUsed || []), ...toolsUsed])),
    escalationId,
    model: MODEL,
    location: LOCATION,
  };
}

/**
 * Deterministic fallback when Vertex is unavailable.
 */
function offlineAgentReply({ message, companionHint, seedChunks, surface, stage }) {
  const citations = (seedChunks || []).slice(0, 4).map((c) => ({
    title: c.title,
    url: c.url,
    stale: Boolean(c.stale),
  }));

  if (surface === "onboarding") {
    const extract = {};
    const trimmed = String(message || "").trim();
    if (stage === "firstName") {
      const parts = trimmed.split(/\s+/).filter(Boolean);
      extract.firstName = parts[0] || "";
      if (parts.length > 1) extract.lastName = parts.slice(1).join(" ");
      const first = extract.firstName;
      return {
        companion: "general",
        text: first
          ? `Nice to meet you, ${first}. What’s your last name?`
          : "Please share your first name so we can set up your account.",
        checklist: [],
        citations: [],
        hitl: false,
        extract,
        toolsUsed: ["offline_fallback"],
        escalationId: null,
        offline: true,
      };
    }
    if (stage === "lastName") {
      extract.lastName = trimmed;
      return {
        companion: "general",
        text: `Thanks. What email address should we use for your account?`,
        checklist: [],
        citations: [],
        hitl: false,
        extract,
        toolsUsed: ["offline_fallback"],
        escalationId: null,
        offline: true,
      };
    }
    if (stage === "email") {
      extract.email = trimmed;
      return {
        companion: "general",
        text:
          "Got it. Create a password (at least 8 characters). It stays private — we never show it in community chat.",
        checklist: [],
        citations: [],
        hitl: false,
        extract,
        toolsUsed: ["offline_fallback"],
        escalationId: null,
        offline: true,
      };
    }
    return {
      companion: "general",
      text: "Thanks — continue with the next step in the app.",
      checklist: [],
      citations: [],
      hitl: false,
      extract,
      toolsUsed: ["offline_fallback"],
      escalationId: null,
      offline: true,
    };
  }

  if (companionHint === "agency") {
    return {
      companion: "agency",
      text:
        "Agency desk (offline mode) — I can help with travel bookings, biometrics/TB appointments, and pre-departure logistics once connectivity returns. For case-specific immigration advice we escalate to a human. Official sources below.",
      checklist: [
        "Share the booking or appointment you need",
        "Keep passport / CoS or CAS details ready",
        "Use only official VFS/TLS / GOV.UK channels",
      ],
      citations,
      hitl: false,
      extract: null,
      toolsUsed: ["offline_fallback"],
      escalationId: null,
      offline: true,
    };
  }

  return {
    companion: "general",
    text:
      "General factual guidance (offline mode). Check your route on GOV.UK, verify sponsor registers, and prepare documents per published rules. Sources may need a live refresh.",
    checklist: [
      "Confirm visa route on GOV.UK",
      "Verify sponsor on the official register",
      "Prepare financial evidence per published rules",
    ],
    citations,
    hitl: false,
    extract: null,
    toolsUsed: ["offline_fallback"],
    escalationId: null,
    offline: true,
  };
}

module.exports = {
  runVertexAgent,
  offlineAgentReply,
  MODEL,
  LOCATION,
  PROJECT,
};
