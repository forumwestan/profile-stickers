# frozen_string_literal: true

module WestanProfileStickers
  # Página mínima, carregada num <iframe> invisível pelo tema, que remove o fundo dos stickers.
  #
  # Por quê: a biblioteca de remoção de fundo (@imgly/background-removal) gera código em tempo
  # de execução (new Function), e o CSP do fórum proíbe isso ('unsafe-eval'). Em vez de liberar
  # 'unsafe-eval' no fórum inteiro, só ESTE documento recebe um CSP próprio que permite.
  #
  # Segurança:
  # - A página não lê parâmetros, cookies nem dados do usuário: só recebe uma imagem por
  #   postMessage da própria origem e devolve o recorte em PNG.
  # - O único script inline tem nonce; o resto só entra por ele ('strict-dynamic').
  # - Só pode ser embutida pelo próprio fórum (frame-ancestors 'self').
  # - Herda de ActionController::Base para não passar pelos filtros de página do Discourse
  #   (check_xhr devolveria o app Ember no lugar desta página).
  class BgRemovalFrameController < ::ActionController::Base
    LIBRARY_URL = "https://cdn.jsdelivr.net/npm/@imgly/background-removal@1.7.0/+esm"

    def show
      raise ActionController::RoutingError, "Not Found" unless SiteSetting.westan_profile_stickers_enabled

      nonce = SecureRandom.base64(16)
      response.headers["Content-Security-Policy"] = [
        "script-src 'nonce-#{nonce}' 'strict-dynamic' 'unsafe-eval' 'wasm-unsafe-eval'",
        "worker-src 'self' blob:",
        "object-src 'none'",
        "base-uri 'none'",
        "form-action 'none'",
        "frame-ancestors 'self'",
      ].join("; ")
      response.headers["X-Frame-Options"] = "SAMEORIGIN"
      response.headers["Referrer-Policy"] = "no-referrer"
      response.headers["Cache-Control"] = "private, max-age=3600"

      render html: page(nonce).html_safe, layout: false
    end

    private

    def page(nonce)
      <<~HTML
        <!doctype html>
        <html><head><meta charset="utf-8"><title>westan-stickers</title></head>
        <body>
        <script type="module" nonce="#{nonce}">
          const LIBRARY_URL = #{LIBRARY_URL.to_json};
          let loader = null;
          const load = () => {
            loader ||= import(LIBRARY_URL)
              .then((mod) => {
                const fn = mod?.removeBackground || mod?.default;
                if (typeof fn !== "function") throw new Error("bg_removal_unavailable");
                return fn;
              })
              .catch((err) => { loader = null; throw err; });
            return loader;
          };

          // Só conversa com a página do próprio fórum que abriu este iframe.
          addEventListener("message", async (event) => {
            if (event.origin !== location.origin || event.source !== parent) return;
            const { id, blob } = event.data || {};
            if (typeof id !== "number" || !(blob instanceof Blob)) return;
            const reply = (msg) => parent.postMessage({ id, ...msg }, location.origin);
            try {
              const removeBackground = await load();
              const cutout = await removeBackground(blob, {
                model: "isnet_quint8",
                output: { format: "image/png", quality: 0.9 },
                progress: (key, current, total) =>
                  reply({ type: "progress", key: String(key || ""), current, total }),
              });
              reply({ type: "done", blob: cutout });
            } catch (err) {
              reply({ type: "error", message: String((err && err.message) || err) });
            }
          });

          parent.postMessage({ type: "ready" }, location.origin);
        </script>
        </body></html>
      HTML
    end
  end
end
