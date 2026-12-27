# brie.ge

Briege's CV, a static page served at https://brie.ge.

- `site/` - the whole site: `index.html`, `style.css`, a 404 page. No build step.
- `Dockerfile`, `nginx.conf` - the image: unprivileged nginx on port 8080.
- `k8s/` - Kubernetes manifests (kustomize).

## Editing the CV

Everything is in `site/index.html`: plain HTML, one `<article class="entry">`
per role.

A few things to know about the markup:

- `class="entry current"` marks the lead role (its date is emphasised).
  Keep it on that one entry.
- In an entry, the `scope` line (one sentence on remit), the `place` span and
  the bullet list are each optional; delete what a role does not need.
- Roles and education run newest first.
- The "Web" contact row shows only on paper.

The phone number is left off on purpose, since the page is public. The
`<meta name="robots" content="noindex">` line keeps search engines away;
remove it once the page should be findable.

Preview: `npx serve site`, or just open `site/index.html`. The page has a print
stylesheet, so the "Print or save as PDF" button (or the browser's own print
command) gives a paper CV, laid out for A4 or Letter.

## Deploy

Same cluster and conventions as the wedding site: a single-node k3s server with
Traefik, and cert-manager with the `letsencrypt` ClusterIssuer already
installed. Traefik redirects all http to https cluster-wide
(`k8s/cluster/traefik-redirect-https.yaml`), so no project needs its own
redirect. There is no registry: the image is built, then copied into the
server's image store over SSH.

1. DNS (INWX): `A` records for `brie.ge` and `www.brie.ge` pointing at the server. They have to
   resolve before the ingress is applied, or the Let's Encrypt HTTP check
   fails.
2. Deploy, from a machine whose SSH key the server accepts (the server's
   firewall only allows SSH from home):

       DEPLOY_HOST=user@server scripts/k8s-remote.sh

   The login needs passwordless sudo for `k3s`. Add `BUILD_HOST=user@host` to
   build on another machine when this one has no Docker, and
   `OVERLAY=k8s/base` to deploy without the ingress.

`www.brie.ge` is served too and redirects to `brie.ge`; both names need an `A`
record. The wildcard `*.brie.ge` is not pointed here.

Try the image locally: `docker build -t briege-cv . && docker run --rm -p 8080:8080 briege-cv`.

## Preview on GitHub Pages

The `gh-pages` branch holds a copy of `site/`, served by GitHub Pages
(Settings -> Pages -> Source "Deploy from a branch", branch `gh-pages`, folder
`/`). Refresh it after changing the site:

    git subtree push --prefix site origin gh-pages

`index.html` links its stylesheet relatively so it works under the `/brie.ge/`
path there; the 404 page uses absolute links and only looks right on the real
site.

Browsers hold on to `style.css`, so after changing it bump the `?v=` number on
the stylesheet link in `index.html` and `404.html`.
