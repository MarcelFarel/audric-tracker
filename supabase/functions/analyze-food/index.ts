// AudricTracker Edge Function: analyze-food
// Calls OpenRouter Chat Completions API directly (zero npm deps -> fast cold start, fail-fast fallback).
// Default models: photo/label -> google/gemini-4-hydrogen, text -> google/gemini-3.8-flash
// Fallback chain: <primary per mode> -> google/gemini-3.8-flash -> google/gemini-3.5-flash-lite
// Supports modes: "photo" | "text" | "nutrition_label"

const OPENROUTER_CHAT_URL = "https://openrouter.ai/api/v1/chat/completions";
const APP_REFERER = "https://audrictracker.app";
const APP_TITLE = "AudricTracker";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-app-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Expose-Headers": "X-Model-Used, X-Fallback-Reason",
};

const VALID_MODES = new Set(["photo", "text", "nutrition_label"]);
const VALID_PHOTO_THINKING = new Set(["low", "medium", "high"]);
const VALID_TEXT_THINKING = new Set(["low", "medium", "high"]);

const FOOD_ANALYSIS_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["meal_title", "confidence", "estimation_notes", "items"],
  properties: {
    meal_title: { type: "string" },
    confidence: { type: "string", enum: ["high", "medium", "low"] },
    estimation_notes: { type: "string" },
    items: {
      type: "array",
      minItems: 1,
      items: {
        type: "object",
        additionalProperties: false,
        required: [
          "name",
          "category",
          "portion_label",
          "estimated_grams",
          "calories",
          "protein_g",
          "carbs_g",
          "fat_g",
          "fiber_g",
          "sugar_g",
          "sodium_mg",
          "micros",
        ],
        properties: {
          name: { type: "string" },
          category: {
            type: "string",
            enum: [
              "Karbo",
              "Protein",
              "Sayur",
              "Buah",
              "Lemak & Bumbu",
              "Minuman",
              "Kemasan",
              "Lainnya",
            ],
          },
          portion_label: { type: "string" },
          estimated_grams: { type: "number" },
          calories: { type: "number" },
          protein_g: { type: "number" },
          carbs_g: { type: "number" },
          fat_g: { type: "number" },
          fiber_g: { type: "number" },
          sugar_g: { type: "number" },
          sodium_mg: { type: "number" },
          micros: {
            type: "object",
            additionalProperties: false,
            required: [
              "vitamin_a_mcg",
              "vitamin_c_mg",
              "vitamin_d_mcg",
              "vitamin_b12_mcg",
              "calcium_mg",
              "iron_mg",
              "potassium_mg",
            ],
            properties: {
              vitamin_a_mcg: { type: "number" },
              vitamin_c_mg: { type: "number" },
              vitamin_d_mcg: { type: "number" },
              vitamin_b12_mcg: { type: "number" },
              calcium_mg: { type: "number" },
              iron_mg: { type: "number" },
              potassium_mg: { type: "number" },
            },
          },
        },
      },
    },
  },
};

const SYSTEM_INSTRUCTION = `Kamu adalah ahli gizi klinis untuk AudricTracker (referensi TKPI Kemenkes RI & USDA).
Aturan ketat:
1. Pecah makanan campuran menjadi komponen terpisah (mis. nasi putih, ayam bakar, tempe orek, kuah/minyak).
2. Kalibrasi porsi Indonesia realistis (1 centong nasi ~100g, 1 piring nasi warteg ~180g, 1 potong ayam sedang ~90g).
3. Anti double-counting lemak/minyak: jika minyak goreng, minyak bumbu, santan, atau saus dipisah sebagai item sendiri, item makanan utamanya WAJIB memakai profil gizi polos/rebus/kukus agar kalori & lemak tidak terhitung ganda. Untuk 1 porsi tumisan rumahan (~100g sayur), estimasi serapan minyak realistis ~0.5 sdm (~7g), kecuali terlihat sangat berminyak/restoran (~1 sdm).
4. Hidden sodium & bumbu Indonesia: untuk masakan tumis, goreng berbumbu, kuah, mie, warteg, atau restoran Indonesia, sertakan estimasi natrium realistis dari garam, kecap, saus tiram, kaldu, atau terasi (bukan hanya natrium alami bahan mentah).
5. Konsistensi Atwater: calories tiap item harus konsisten dengan 4*protein_g + 4*max(0, carbs_g - fiber_g/2) + 9*fat_g.
6. Sertakan 7 mikronutrisi (Vit A mcg, Vit C mg, Vit D mcg, Vit B12 mcg, Kalsium mg, Zat Besi mg, Kalium mg).
7. Kriteria confidence ketat: set "high" HANYA jika foto jelas dengan porsi terbaca, ATAU mode nutrition_label terbaca jelas, ATAU input teks mencantumkan cara masak DAN takaran/berat spesifik. Jika teks singkat tanpa cara masak/berat (mis. "kangkung"), WAJIB set "medium" atau "low".
8. Mode nutrition_label: baca tepat sesuai 1 takaran saji sebagai 1 item (jangan dipecah). Untuk 7 mikronutrisi yang tidak tercantum di kemasan, WAJIB isi 0 (jangan mengarang). Konversi kJ ke kkal (kJ / 4.184) dan garam (g) ke natrium (garam_g * 400 mg) bila diperlukan.
9. Semua label memakai Bahasa Indonesia santai, rapi, dan singkat. estimation_notes WAJIB sangat ringkas (maks. 12 kata, contoh: "Asumsi: nasi 180g, minyak 0.5 sdm").`;

interface AnalyzeRequest {
  mode?: string;
  image_base64?: string;
  mime_type?: string;
  text?: string;
  user_note?: string;
}

const RETRYABLE_STATUSES = new Set([408, 429, 500, 502, 503, 504]);

function isTimeoutError(err: unknown): boolean {
  if (!(err instanceof Error)) return false;
  const name = err.name.toLowerCase();
  const msg = err.message.toLowerCase();
  return (
    name === "timeouterror" ||
    name === "aborterror" ||
    msg.includes("timed out") ||
    msg.includes("aborted")
  );
}

function isRetryableThrow(err: unknown): boolean {
  if (!(err instanceof Error)) return false;
  if (isTimeoutError(err)) return true;
  const msg = err.message.toLowerCase();
  return (
    msg.includes("network") ||
    msg.includes("fetch") ||
    msg.includes("503") ||
    msg.includes("429")
  );
}

function extractOutputText(data: Record<string, unknown>): string {
  const choices = data.choices;
  if (!Array.isArray(choices) || choices.length === 0) return "";

  const first = choices[0];
  if (!first || typeof first !== "object") return "";

  const message = (first as Record<string, unknown>).message;
  if (!message || typeof message !== "object") return "";

  const content = (message as Record<string, unknown>).content;
  if (typeof content === "string") return content;

  if (Array.isArray(content)) {
    const texts: string[] = [];
    for (const part of content) {
      if (
        part &&
        typeof part === "object" &&
        (part as Record<string, unknown>).type === "text" &&
        typeof (part as Record<string, unknown>).text === "string"
      ) {
        texts.push((part as Record<string, unknown>).text as string);
      }
    }
    return texts.join("");
  }

  return "";
}

function cleanJsonText(raw: string): string {
  let s = raw.trim();
  if (s.startsWith("```")) {
    s = s.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/, "").trim();
  }
  return s;
}

function stripModelPrefix(model: string): string {
  const base = model.split("/").pop() ?? model;
  return base.replace(/:.*$/, "").trim();
}

function resolvePrimaryModel(mode: "photo" | "text" | "nutrition_label"): string {
  const globalModel = Deno.env.get("OPENROUTER_MODEL")?.trim();
  const photoModel = Deno.env.get("OPENROUTER_PHOTO_MODEL")?.trim();
  const textModel = Deno.env.get("OPENROUTER_TEXT_MODEL")?.trim();
  const labelModel = Deno.env.get("OPENROUTER_LABEL_MODEL")?.trim();

  if (mode === "photo") {
    return photoModel || globalModel || "google/gemini-4-hydrogen";
  }
  if (mode === "text") {
    return textModel || globalModel || "google/gemini-3.8-flash";
  }
  return labelModel || photoModel || globalModel || "google/gemini-4-hydrogen";
}

function resolveModeThinkingLevel(
  mode: "photo" | "text" | "nutrition_label",
): "low" | "medium" | "high" {
  if (mode === "nutrition_label") return "low";
  if (mode === "photo") {
    const envVal = Deno.env.get("OPENROUTER_PHOTO_THINKING_LEVEL")?.trim();
    if (envVal && VALID_PHOTO_THINKING.has(envVal)) {
      return envVal as "low" | "medium" | "high";
    }
    return "medium";
  }
  const envVal = Deno.env.get("OPENROUTER_TEXT_THINKING_LEVEL")?.trim();
  if (envVal && VALID_TEXT_THINKING.has(envVal)) {
    return envVal as "low" | "medium" | "high";
  }
  return "low";
}

function resolveReasoningConfig(
  model: string,
  modeThinkingLevel: "low" | "medium" | "high",
  isFallback: boolean,
): { effort: string; exclude: boolean } | undefined {
  if (model.endsWith(":free") || model.includes("flash-lite")) {
    return undefined;
  }
  return {
    effort: isFallback ? "low" : modeThinkingLevel,
    exclude: true,
  };
}

function resolveTimeoutMs(
  model: string,
  mode: "photo" | "text" | "nutrition_label",
): number {
  if (model.includes("flash-lite")) return 12_000;
  if (model.includes("gemini-3.8-flash")) return 16_000;
  if (model.includes("neon")) return mode === "photo" ? 32_000 : 22_000;
  return mode === "photo" ? 28_000 : mode === "nutrition_label" ? 22_000 : 18_000;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }

  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
    });
  }

  const requiredSecret = Deno.env.get("APP_AI_SECRET")?.trim();
  if (requiredSecret) {
    const providedSecret = req.headers.get("x-app-secret")?.trim();
    if (providedSecret !== requiredSecret) {
      return new Response(JSON.stringify({ error: "Akses AI ditolak." }), {
        status: 401,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      });
    }
  }

  const apiKey = Deno.env.get("OPENROUTER_API_KEY")?.trim();
  if (!apiKey) {
    return new Response(
      JSON.stringify({ error: "OPENROUTER_API_KEY belum dikonfigurasi." }),
      {
        status: 500,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      },
    );
  }

  try {
    const body = (await req.json()) as AnalyzeRequest;
    const rawMode = body.mode ?? "photo";
    if (!VALID_MODES.has(rawMode)) {
      return new Response(
        JSON.stringify({ error: "Mode analisis tidak valid." }),
        {
          status: 400,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        },
      );
    }
    const mode = rawMode as "photo" | "text" | "nutrition_label";

    if (body.image_base64 && body.image_base64.length > 2_500_000) {
      return new Response(
        JSON.stringify({ error: "Ukuran foto terlalu besar." }),
        {
          status: 413,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        },
      );
    }

    const trimmedText = body.text?.trim() ?? "";
    const trimmedNote = body.user_note?.trim() ?? "";
    if (trimmedText.length > 1500 || trimmedNote.length > 400) {
      return new Response(
        JSON.stringify({ error: "Teks terlalu panjang." }),
        {
          status: 400,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        },
      );
    }

    if ((mode === "photo" || mode === "nutrition_label") && !body.image_base64) {
      return new Response(JSON.stringify({ error: "Foto diperlukan." }), {
        status: 400,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      });
    }

    if (mode === "text" && trimmedText.length < 2) {
      return new Response(
        JSON.stringify({ error: "Deskripsi makanan diperlukan." }),
        {
          status: 400,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        },
      );
    }

    const promptParts: string[] = [];
    if (mode === "photo") {
      promptParts.push(
        "Analisis foto makanan ini menjadi daftar item nutrisi per komponen.",
      );
    } else if (mode === "nutrition_label") {
      promptParts.push(
        "Baca tabel Informasi Nilai Gizi pada kemasan ini untuk 1 takaran saji sebagai 1 item. Gunakan nama produk jika terlihat.",
      );
    } else {
      promptParts.push(
        `Analisis makanan berikut menjadi daftar item nutrisi: "${trimmedText}"`,
      );
    }

    if (trimmedNote.length > 0) {
      promptParts.push(`Catatan tambahan pengguna: "${trimmedNote}"`);
    }

    const userContent: Array<Record<string, unknown>> = [
      { type: "text", text: promptParts.join("\n") },
    ];

    if (body.image_base64) {
      const mimeType = body.mime_type || "image/jpeg";
      userContent.push({
        type: "image_url",
        image_url: {
          url: `data:${mimeType};base64,${body.image_base64}`,
        },
      });
    }

    const primaryModel = resolvePrimaryModel(mode);
    const modeThinkingLevel = resolveModeThinkingLevel(mode);
    const maxTokens = mode === "photo" ? 4096 : 2000;

    const fallbackModels = [
      primaryModel,
      "google/gemini-3.8-flash",
      "google/gemini-3.5-flash-lite",
    ].filter((m, idx, arr) => arr.indexOf(m) === idx);

    const fallbackTrace: string[] = [];
    let lastErrorMessage = "Gagal menganalisis makanan.";
    let lastFailureStatus = 502;

    for (let i = 0; i < fallbackModels.length; i++) {
      const candidate = fallbackModels[i];
      const hasNext = i < fallbackModels.length - 1;
      const timeoutMs = resolveTimeoutMs(candidate, mode);
      const reasoning = resolveReasoningConfig(candidate, modeThinkingLevel, i > 0);

      const requestBody = {
        model: candidate,
        messages: [
          { role: "system", content: SYSTEM_INSTRUCTION },
          { role: "user", content: userContent },
        ],
        max_tokens: maxTokens,
        ...(reasoning ? { reasoning } : {}),
        provider: { require_parameters: true },
        response_format: {
          type: "json_schema",
          json_schema: {
            name: "food_analysis",
            strict: true,
            schema: FOOD_ANALYSIS_SCHEMA,
          },
        },
      };

      let res: Response;
      let rawText: string;
      try {
        res = await fetch(OPENROUTER_CHAT_URL, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "Authorization": `Bearer ${apiKey}`,
            "HTTP-Referer": APP_REFERER,
            "X-Title": APP_TITLE,
          },
          body: JSON.stringify(requestBody),
          signal: AbortSignal.timeout(timeoutMs),
        });
        rawText = await res.text();
      } catch (err) {
        const reason = isTimeoutError(err) ? "timeout" : "network";
        lastErrorMessage =
          err instanceof Error
            ? err.message
            : "Gagal menghubungi OpenRouter API.";
        lastFailureStatus = 504;
        if (hasNext && isRetryableThrow(err)) {
          fallbackTrace.push(`${stripModelPrefix(candidate)}:${reason}`);
          console.warn("[analyze-food] fallback", { candidate, reason, mode });
          continue;
        }
        return new Response(JSON.stringify({ error: lastErrorMessage }), {
          status: 504,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        });
      }

      if (!res.ok) {
        if (res.status === 402) {
          return new Response(
            JSON.stringify({
              error: "Saldo atau batas kredit OpenRouter habis.",
            }),
            {
              status: 402,
              headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
            },
          );
        }

        let errMsg = `HTTP ${res.status}`;
        try {
          const errJson = JSON.parse(rawText);
          errMsg =
            errJson?.error?.message ||
            errJson?.message ||
            `${errMsg}: ${rawText}`;
        } catch {
          if (rawText) errMsg = `${errMsg}: ${rawText}`;
        }
        lastErrorMessage = errMsg;
        lastFailureStatus =
          res.status >= 400 && res.status < 600 ? res.status : 502;

        if (hasNext && RETRYABLE_STATUSES.has(res.status)) {
          fallbackTrace.push(`${stripModelPrefix(candidate)}:${res.status}`);
          console.warn("[analyze-food] fallback", {
            candidate,
            reason: String(res.status),
            mode,
          });
          continue;
        }
        return new Response(JSON.stringify({ error: errMsg }), {
          status: lastFailureStatus,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        });
      }

      let parsed: Record<string, unknown> | null = null;
      let parseReason: string | null = null;
      try {
        const data = JSON.parse(rawText) as Record<string, unknown>;
        if (data.error && typeof data.error === "object") {
          const errObj = data.error as Record<string, unknown>;
          const code = errObj.code;
          const message =
            typeof errObj.message === "string"
              ? errObj.message
              : "Error dari provider OpenRouter.";
          if (Number(code) === 402) {
            return new Response(
              JSON.stringify({
                error: "Saldo atau batas kredit OpenRouter habis.",
              }),
              {
                status: 402,
                headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
              },
            );
          }
          lastErrorMessage = message;
          parseReason = code ? `provider_${String(code)}` : "provider_error";
        } else {
          const outputText = cleanJsonText(extractOutputText(data));
          if (!outputText) {
            parseReason = "empty";
            lastErrorMessage = "Respons AI kosong.";
          } else {
            const obj = JSON.parse(outputText);
            if (
              obj &&
              typeof obj === "object" &&
              Array.isArray((obj as Record<string, unknown>).items) &&
              ((obj as Record<string, unknown>).items as unknown[]).length > 0
            ) {
              parsed = obj as Record<string, unknown>;
            } else {
              parseReason = "invalid_json";
              lastErrorMessage = "Format nutrisi AI tidak lengkap.";
            }
          }
        }
      } catch {
        parseReason = "invalid_json";
        lastErrorMessage = "Format JSON AI tidak valid.";
      }

      if (!parsed) {
        lastFailureStatus = 502;
        if (hasNext) {
          fallbackTrace.push(
            `${stripModelPrefix(candidate)}:${parseReason ?? "invalid_json"}`,
          );
          console.warn("[analyze-food] fallback", {
            candidate,
            reason: parseReason ?? "invalid_json",
            mode,
          });
          continue;
        }
        return new Response(JSON.stringify({ error: lastErrorMessage }), {
          status: 502,
          headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
        });
      }

      const responseHeaders: Record<string, string> = {
        ...CORS_HEADERS,
        "Content-Type": "application/json",
        "X-Model-Used": stripModelPrefix(candidate),
      };
      if (fallbackTrace.length > 0) {
        responseHeaders["X-Fallback-Reason"] = fallbackTrace.join(" -> ");
      }

      return new Response(JSON.stringify(parsed), {
        status: 200,
        headers: responseHeaders,
      });
    }

    return new Response(JSON.stringify({ error: lastErrorMessage }), {
      status: lastFailureStatus,
      headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
    });
  } catch (err) {
    const message =
      err instanceof Error ? err.message : "Gagal menganalisis makanan.";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
    });
  }
});
