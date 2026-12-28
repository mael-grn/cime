// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

const DPBRA_UPSTREAM = "https://public-api.meteofrance.fr/public/DPBRA/v1/massif/BRA";
const DPOBS_UPSTREAM = "https://public-api.meteofrance.fr/public/DPObs/v2/station/horaire";

const BERA_TTL_SECONDS = 21600; // 6 hours
const NIVOSE_TTL_SECONDS = 3600; // 1 hour

const MASSIF_ID_RE = /^\d{1,3}$/;
const STATION_ID_RE = /^[0-9A-Za-z]{6,12}$/;

function jsonError(status, message) {
  return new Response(JSON.stringify({ error: message }), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
    },
  });
}

async function handleProxiedRequest({
  request,
  ctx,
  upstreamUrl,
  apiKey,
  accept,
  ttlSeconds,
  routeTag,
}) {
  if (!apiKey) {
    console.error(JSON.stringify({ event: "missing_secret", route: routeTag }));
    return jsonError(503, "Upstream API key not configured");
  }

  const cache = caches.default;
  const cacheKey = new Request(upstreamUrl.toString(), { method: "GET" });

  const cached = await cache.match(cacheKey);
  if (cached) {
    const hitHeaders = new Headers(cached.headers);
    hitHeaders.set("x-cime-cache", "HIT");
    return new Response(cached.body, {
      status: cached.status,
      statusText: cached.statusText,
      headers: hitHeaders,
    });
  }

  let upstreamResponse;
  try {
    upstreamResponse = await fetch(upstreamUrl.toString(), {
      method: "GET",
      headers: {
        apikey: apiKey,
        accept,
        "user-agent": "Cime-Proxy/1.0 (+https://github.com/mael-grn/cime)",
      },
      cf: {
        cacheEverything: false,
      },
    });
  } catch (err) {
    console.error(
      JSON.stringify({
        event: "upstream_fetch_error",
        route: routeTag,
        error: err instanceof Error ? err.message : String(err),
      }),
    );
    return jsonError(502, "Upstream fetch failed");
  }

  if (upstreamResponse.status !== 200) {
    console.warn(
      JSON.stringify({
        event: "upstream_non_200",
        route: routeTag,
        status: upstreamResponse.status,
      }),
    );
    const errHeaders = new Headers();
    const ct = upstreamResponse.headers.get("content-type");
    if (ct) errHeaders.set("content-type", ct);
    errHeaders.set("cache-control", "no-store");
    errHeaders.set("x-cime-cache", "BYPASS");
    return new Response(upstreamResponse.body, {
      status: upstreamResponse.status,
      headers: errHeaders,
    });
  }

  const responseHeaders = new Headers();
  responseHeaders.set(
    "content-type",
    upstreamResponse.headers.get("content-type") || accept,
  );
  responseHeaders.set("cache-control", `public, max-age=${ttlSeconds}`);
  responseHeaders.set("x-cime-cache", "MISS");

  const clientResponse = new Response(upstreamResponse.body, {
    status: 200,
    headers: responseHeaders,
  });

  const toCache = clientResponse.clone();
  ctx.waitUntil(cache.put(cacheKey, toCache));

  return clientResponse;
}

export default {
  async fetch(request, env, ctx) {
    if (request.method !== "GET") {
      return jsonError(405, "Method not allowed");
    }

    const url = new URL(request.url);

    if (url.pathname === "/health") {
      return new Response(
        JSON.stringify({ ok: true, service: "cime-meteofrance-proxy" }),
        {
          status: 200,
          headers: {
            "content-type": "application/json; charset=utf-8",
            "cache-control": "no-store",
          },
        },
      );
    }

    if (url.pathname === "/dpbra/massif/BRA") {
      const massifId = url.searchParams.get("id-massif") || "";
      if (!MASSIF_ID_RE.test(massifId)) {
        return jsonError(400, "Invalid id-massif");
      }
      const upstreamUrl = new URL(DPBRA_UPSTREAM);
      upstreamUrl.searchParams.set("id-massif", massifId);
      upstreamUrl.searchParams.set("format", "xml");

      return handleProxiedRequest({
        request,
        ctx,
        upstreamUrl,
        apiKey: env.METEOFRANCE_DPBRA_API_KEY,
        accept: "application/xml",
        ttlSeconds: BERA_TTL_SECONDS,
        routeTag: "dpbra",
      });
    }

    if (url.pathname === "/dpobs/station/horaire") {
      const stationId = url.searchParams.get("id_station") || "";
      if (!STATION_ID_RE.test(stationId)) {
        return jsonError(400, "Invalid id_station");
      }
      const upstreamUrl = new URL(DPOBS_UPSTREAM);
      upstreamUrl.searchParams.set("id_station", stationId);
      upstreamUrl.searchParams.set("format", "json");

      return handleProxiedRequest({
        request,
        ctx,
        upstreamUrl,
        apiKey: env.METEOFRANCE_DPOBS_API_KEY,
        accept: "application/json",
        ttlSeconds: NIVOSE_TTL_SECONDS,
        routeTag: "dpobs",
      });
    }

    return jsonError(404, "Not found");
  },
};
