export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const key = request.headers.get("x-app-key");

    if (!env.APP_KEY || key !== env.APP_KEY) {
      return new Response("Not found", { status: 404 });
    }
    if (url.pathname !== "/translations.db") {
      return new Response("Not found", { status: 404 });
    }

    return env.ASSETS.fetch(request);
  },
};
