# Westan Profile Stickers

Plugin de servidor gratuito e leve para o Discourse que habilita até **4 stickers interativos (peelable)** ao redor do avatar na página de perfil de membros do grupo VIP elegível (`vip_elegivel`).

A remoção de fundo opcional roda **100% no navegador do próprio usuário** (sem custo e sem chave de API externa). Este plugin cuida da persistência pública dos stickers no perfil e fornece um proxy seguro de imagem (com proteção SSRF) para URLs externas sem cabeçalho CORS.

## Recursos

- **Exclusivo VIP elegível:** valida no servidor se o membro pertence ao grupo configurado em `westan_profile_stickers_vip_group` (padrão: `vip_elegivel`).
- **Persistência pública no perfil:** salva até 4 stickers por usuário em `UserCustomField` e os serializa no perfil para que todos os visitantes vejam.
- **Proxy CORS seguro (`GET /westan-stickers/fetch-image`):** permite que o recorte de fundo no navegador funcione até com URLs externas que bloqueiam CORS, validando contra SSRF (`FinalDestination::SSRFDetector`) e restringindo a `image/png`, `image/jpeg`, `image/webp` e `image/gif`.
- **Página isolada de remoção de fundo (`GET /westan-stickers/bg-removal-frame`):** a biblioteca de remoção de fundo precisa de `'unsafe-eval'`, que o CSP do fórum proíbe. O tema abre esta página num iframe invisível, que tem um CSP próprio liberando isso só nela; o resto do fórum continua protegido. A página não lê dados do usuário: só recebe a imagem por `postMessage` da própria origem e devolve o recorte.

## Instalação no Discourse (Docker)

1. Publique esta pasta em um repositório Git (por exemplo, `forumwestan/profile-stickers`).
2. Em `/var/discourse/containers/app.yml`, adicione o clone na seção `hooks.after_code` dentro de `$home/plugins`:
   ```yaml
   - git clone https://github.com/forumwestan/profile-stickers.git westan-profile-stickers
   ```
3. Execute o rebuild:
   ```bash
   cd /var/discourse
   sudo ./launcher rebuild app
   ```
4. Nenhuma chave de API externa é necessária. Opcionalmente, ajuste o nome do grupo em **Admin → Plugins → Configurações** (`westan_profile_stickers_vip_group`, padrão `vip_elegivel`).
