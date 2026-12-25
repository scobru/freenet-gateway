# freenet-gateway

A public Freenet gateway for CapRover, like try.freenet.org: visitors open Freenet apps (River, ...) in their browser
without installing anything. The node runs in Freenet's **hosted mode**, so each visitor gets their own
delegate-secret namespace, with per-user rate and storage limits, and data reclaimed after inactivity.

Keep it separate from [freenet-node](https://github.com/scobru/freenet-node), the private node your own apps use:
this one faces the internet.

## How it works

```
browser --HTTPS--> CapRover nginx --HTTP--> Caddy :80 --loopback--> freenet 127.0.0.1:7509
```

Hosted mode honors a visitor's `userToken` only on a loopback connection carrying `X-Forwarded-Proto: https`.
CapRover's nginx runs in another container, so Caddy runs in this one: it sets `X-Forwarded-Proto: https` and
`X-Freenet-Client-IP` (the visitor's IP, from nginx's `X-Forwarded-For`), overwriting whatever the client sent.

## Deploy on CapRover

1. CapRover → Apps → create `freenet-gateway`, tick **Has Persistent Data**.
2. App Configs → Persistent Directories:
   - `/root/.local/share/freenet` (node data, visitors' secrets)
   - `/root/.config/freenet` (node config)
3. App Configs → Environment Variables: `FREENET_ALLOWED_HOST` = the public domain, e.g. `try.example.com`. The
   container refuses to start without it.
4. HTTP Settings:
   - connect the domain and enable HTTPS;
   - tick **Force HTTPS by redirecting all HTTP traffic to HTTPS** (required: Caddy tells the node every request
     came over HTTPS, which is only true when nginx never proxies plain HTTP);
   - tick **Websocket Support**;
   - Container HTTP Port: `80` (default).
5. Deployment: this repository (branch `main`), or `caprover deploy` from a clone.

## Custom domains

The gateway can serve one Freenet web app at a domain of its own, e.g. `https://radica.example.com/` (freenet-core
[docs/custom-domains.md](https://github.com/freenet/freenet-core/blob/main/docs/custom-domains.md)). CapRover's nginx
does TLS for each connected domain, so no `on_demand_tls` is needed: Caddy marks every Host other than
`FREENET_ALLOWED_HOST` with `X-Freenet-Custom-Domain-Site: 1`, and strips that header on the gateway's own domain.

1. App Configs → Environment Variables: `FREENET_CUSTOM_DOMAIN_TARGET` = the gateway's domain (same as
   `FREENET_ALLOWED_HOST`, which must stay a single host). Save and update: the node restarts.
2. DNS of the custom domain:

   ```text
   radica.example.com.            CNAME  try.example.com.
   _freenet.radica.example.com.   TXT    "contract=<web container id>"
   ```

3. HTTP Settings → Connect New Domain `radica.example.com` → Enable HTTPS (Force HTTPS and Websocket Support are
   already on for the app).
4. Check `https://try.example.com/v1/hosted/domains`, then open `https://radica.example.com/`.

Only domains you connect in CapRover reach the container, so nobody else can point a domain at the gateway and get it
served.

Link previews: at `/` of a custom domain the node answers its shell page (title "Freenet", no app meta), and crawlers
(X, Mastodon, Telegram, Discord, ...) run no JS. Caddy rewrites their `/` to `/index.html`, which the node serves raw,
so a shared link shows the app's own title and Open Graph card. Browsers and the gateway's own domain are left alone.

## Tuning

Set as environment variables in CapRover (defaults are the node's own unless noted):

| Variable | Default | Meaning |
|---|---|---|
| `HOSTED_MAX_ACTIVE_USERS` | `200` (set here) | Visitors connected at once; past it, new ones get a "busy" page |
| `PER_USER_OP_RATE_LIMIT` | `10` | Contract operations per second, per visitor |
| `PER_USER_SECRET_QUOTA` | 4 MiB | Secret storage per visitor |
| `MAX_HOSTING_DISK` | 32 GiB | Disk cap for contract state and code |

## Security

- Visitors' secrets (identities, room keys) are stored on this server: tell users it is a demo, and that their own
  node keeps their keys on their own device.
- Do not add a port mapping: the only way in is through CapRover's nginx and Caddy.
- The node's API listens on loopback only; other CapRover apps cannot reach it. Use freenet-node for them.
- Caddy rejects any WebSocket upgrade carrying `authToken` to paths other than `/v1/contract/command` and
  `/v2/contract/command` (and any `/permission/*` request carrying `authToken`), preventing a sandboxed contract from
  using the shell's `freenetBridge` to subscribe to `/permission/events/ws` with the visitor's hosted `userToken`.
