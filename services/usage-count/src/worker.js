const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_BODY_BYTES = 36;

function jsonError(status, message) {
  return new Response(JSON.stringify({ error: message }), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname !== "/check-in") return jsonError(404, "Not found");
    if (request.method !== "POST") {
      return new Response(null, { status: 405, headers: { allow: "POST", "cache-control": "no-store" } });
    }

    const mediaType = request.headers.get("content-type")?.split(";", 1)[0].trim().toLowerCase();
    const declaredLength = Number(request.headers.get("content-length"));
    if (mediaType !== "text/plain" || (Number.isFinite(declaredLength) && declaredLength > MAX_BODY_BYTES)) {
      return jsonError(400, "Expected a UUID as text/plain");
    }

    const reader = request.body?.getReader();
    if (!reader) return jsonError(400, "Missing code");
    const bytes = new Uint8Array(MAX_BODY_BYTES);
    let offset = 0;
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (offset + value.length > MAX_BODY_BYTES) {
        await reader.cancel();
        return jsonError(400, "Invalid length");
      }
      bytes.set(value, offset);
      offset += value.length;
    }
    const body = new TextDecoder().decode(bytes.subarray(0, offset));
    if (new TextEncoder().encode(body).byteLength !== MAX_BODY_BYTES || !UUID_PATTERN.test(body)) {
      return jsonError(400, "Expected a UUID as text/plain");
    }

    const day = new Date().toISOString().slice(0, 10);
    await env.DB.prepare(
      "INSERT INTO installations (installation_id, last_seen_day) VALUES (?1, ?2) " +
      "ON CONFLICT(installation_id) DO UPDATE SET last_seen_day = excluded.last_seen_day"
    ).bind(body.toLowerCase(), day).run();
    return new Response(null, { status: 204, headers: { "cache-control": "no-store" } });
  },

  async scheduled(_controller, env) {
    const cutoff = new Date(Date.now() - 30 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10);
    await env.DB.prepare("DELETE FROM installations WHERE last_seen_day <= ?1").bind(cutoff).run();
  },
};
