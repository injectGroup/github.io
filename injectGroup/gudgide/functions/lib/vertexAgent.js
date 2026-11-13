/**
 * Vertex AI Gemini agent — single model, General|Agency personas, tool loop.
 */
const { VertexAI, FunctionDeclarationSchemaType } = require("@google-cloud/vertexai");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const LOCATION = process.env.VERTEX_LOCATION || "us-central1";
const MODEL = process.env.VERTEX_MODEL || "gemini-2.0-flash-001";

const toolDeclarations = [
  {
    name: "retrieve_sources",
    description:
      "Retrieve timestamped GOV.UK / NHS / credit guidance chunks for the user question.",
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
- You ONLY draft a short reply for the user's free-text and may propose_field_update for the current field.
- Do NOT invent new stages, skip age/VPN/location/pathway gates, or claim the account was created.
- If the user gives first+last when asked for first name, extract firstName only (or both via propose_field_update) and ask them to confirm.
- Password/OTP: never echo secrets; acknowledge briefly and ask them to continue in the app field.
`
      : "";

  return `You are the gudgide AI guide for Nigerian ↔ UK migration and settlement.
You speak as ONE of two personas in every reply:
- general (square bot): everyday factual GOV.UK / NHS / credit guidance
- agency (circle bot): travel bookings, biometrics/TB appointments, meet & greet, document packs, logistics

Keyword companion hint for this turn: ${companionHint}.
Prefer that persona unless the user clearly needs the other; if you override, set companionOverrideReason.

Compliance:
- General facts only with citations from retrieved official sources.
- NEVER give personalised immigration advice (should I apply, will I get the visa, my refusal, asylum strategy).
- On personalised advice or distress: call create_escalation and set hitl=true.
- Contact sharing / WhatsApp / Telegram / phone dumps: call flag_moderation.
- If retrieved chunks are stale, warn the user to open the live GOV.UK/NHS URL.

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

  const vertexAI = new VertexAI({ project: PROJECT, location: LOCATION });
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
    tools: [{ functionDeclarations: toolDeclarations }],
    generationConfig: {
      temperature: 0.3,
      maxOutputTokens: 2048,
      responseMimeType: "application/json",
    },
  });

  const historyText = (history || [])
    .slice(-6)
    .map((h) => `${h.role || "user"}: ${h.text || ""}`)
    .join("\n");

  const seed =
    seedChunks && seedChunks.length
      ? `\nPre-retrieved sources:\n${JSON.stringify(seedChunks.slice(0, 6))}`
      : "";

  const contents = [
    {
      role: "user",
      parts: [
        {
          text: `User message: ${message}\n${historyText ? `Recent history:\n${historyText}` : ""}${seed}\nReturn the JSON reply after any needed tool calls.`,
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

  const finalParts = result?.response?.candidates?.[0]?.content?.parts || [];
  const textPart = finalParts.find((p) => p.text)?.text || "";
  const parsed = parseJsonLoose(textPart) || {};

  const companion =
    parsed.companion === "agency" || parsed.companion === "general"
      ? parsed.companion
      : companionHint;

  return {
    companion,
    companionOverrideReason: parsed.companionOverrideReason || null,
    text:
      parsed.text ||
      "I could not draft a grounded answer. Please check the official GOV.UK sources below.",
    checklist: Array.isArray(parsed.checklist) ? parsed.checklist.slice(0, 8) : [],
    citations: Array.isArray(parsed.citations)
      ? parsed.citations
          .filter((c) => c && c.url)
          .map((c) => ({
            title: String(c.title || "Source"),
            url: String(c.url),
            stale: Boolean(c.stale),
          }))
          .slice(0, 8)
      : [],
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
    if (stage === "firstName") {
      const parts = String(message).trim().split(/\s+/);
      extract.firstName = parts[0] || "";
      if (parts.length > 1) extract.lastName = parts.slice(1).join(" ");
    } else if (stage === "lastName") {
      extract.lastName = String(message).trim();
    } else if (stage === "email") {
      extract.email = String(message).trim();
    }
    return {
      companion: "general",
      text:
        "Thanks — I captured what I could from your message. Continue with the next step in the app.",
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
