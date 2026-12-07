# altaserver-docker

Runs [CodeAlta Server](https://codealta.io/docs/fleet/) in a container on a Synology NAS, behind the reverse proxy of DSM: a GitHub workflow builds the image to `ghcr.io/martinskuta/altaserver` for amd64 and arm64, and two Portainer stacks run the Server and Watchtower.

The image holds the .NET runtime and a starting copy of the Server. The Server then updates itself in its data folder, with a database backup and a rollback; Watchtower replaces the container only when the .NET runtime image changes ([why](docs/adr/0001-server-updates-itself-in-the-data-root.md)). The Server answers plain HTTP on the NAS's loopback, and the reverse proxy of DSM serves it over HTTPS at your domain ([why](docs/adr/0002-behind-the-dsm-reverse-proxy-on-the-host-network.md)). The words used here are in [GLOSSARY.md](GLOSSARY.md).

## 1. Publish the image

1. Push to `main`. The **Build image** workflow (`.github/workflows/build.yml`) builds and pushes `:latest` and a dated tag such as `:20261207`. Run it by hand from the **Actions** tab at any time.
2. After the first build, check that **Packages > altaserver** on your GitHub profile is **Public**, so the NAS pulls it without a token; a package built from a public repository is. If it shows **Private**, change it in **Package settings > Change visibility**. It holds nothing of yours.

Every Sunday the workflow checks the `mcr.microsoft.com/dotnet/aspnet:10.0` image and rebuilds only when it changed. GitHub turns scheduled workflows off in a public repository after 60 days without a commit and sends you an email first: turn it on again from the **Actions** tab, or push anything.

## 2. Prepare the NAS

1. In **File Station**, create `/volume1/docker/altaserver/data`, signed in as the DSM user that should own the Server's files.
2. Over SSH, `id <that-user>` gives its numbers, such as `uid=1026(martin) gid=100(users)`. Put them in the `user:` line of [stacks/altaserver.yml](stacks/altaserver.yml) (`"1026:100"`). The container never runs as root.
3. In **Control Panel > Login Portal > Advanced > Reverse Proxy**, create a rule from `HTTPS`, your domain (such as `my.url.com`), port `443`, to `HTTP`, `127.0.0.1`, port `2586`. Give `127.0.0.1` rather than `localhost`, which can mean the IPv6 `::1` where the Server does not listen. Under **Custom Header**, click **Create > WebSocket**: devices keep a connection open to the Server. Give the domain a certificate in **Control Panel > Security > Certificate**.

The domain must also resolve at home: with NAT loopback on your router, or a local DNS entry for it.

## 3. Deploy the stacks

In **Portainer > Stacks > Add stack**:

1. Name it `altaserver` and paste [stacks/altaserver.yml](stacks/altaserver.yml) **without** its two `--trusted-proxy` lines, until you have claimed the Server (step 4).
2. Name it `watchtower` and paste [stacks/watchtower.yml](stacks/watchtower.yml). It replaces only containers labelled `com.centurylinklabs.watchtower.enable=true`, every day at 04:00, and deletes the old images.

The stack runs on the host network: the Server listens on `http://127.0.0.1:2586` of the NAS, which only the reverse proxy reaches, and opens no port to the network.

## 4. Claim the Server

Until it has an owner, the Server accepts its setup code only from its own loopback address. The reverse proxy of DSM connects from there, so the claim goes through it, as long as the Server does not yet trust it as a proxy.

1. In the console of the `altaserver` container in Portainer (or `docker exec -it altaserver sh` over SSH):

   ```sh
   altaserver setup-code --data-root /data
   ```

   The setup code works for 30 minutes; run it again for a new one.
2. In CodeAlta Desktop, open **Settings > Fleet > Server > Create my server… > It runs already**, give the address `https://my.url.com` (no pin: the certificate of the domain is trusted) and the setup code, and keep the recovery key it shows at the end. CodeAlta keeps the address you claim with and documents no way to change it.
3. In **Portainer > Stacks > altaserver > Editor**, add the two `--trusted-proxy` lines back and click **Update the stack**. The Server then sees the real address of each caller in what the proxy forwards, for its limits and its audit log, instead of counting everyone as the proxy.

## Updates

- **Server updates**: set the policy on the card of the Server in **Settings > Fleet > Server** (**Updates**), or update all machines at once from there. The Server keeps its versions in `versions/` of its data folder, so they survive a new container.
- **Image updates**: the workflow and Watchtower above; nothing to do.

## Troubleshooting

- **502 from the domain**: the proxy reaches nothing at its destination. Check that the stack runs, that the rule forwards to `HTTP` `127.0.0.1:2586`, and `altaserver status --data-root /data` in the container.
- **Devices drop and reconnect about once a minute**: raise the timeouts of the rule in **Advanced Settings** of the reverse proxy.

## Backups

The data folder holds the database, the `keys/` that open its secrets, and the installed Server versions.

- Turn on **Snapshot Replication** for the shared folder that holds it: a Btrfs snapshot is taken at one instant, which the database recovers from, unlike a copy made file by file while it writes.
- Keep **Hyper Backup** of `/volume1/docker/altaserver/data` for copies off the NAS.
- Always restore `keys/` with the database it belongs to: the database's secrets open only with that key ring.

## Build and test locally

```sh
docker build -t altaserver:test .
docker run --rm -p 2586:2586 -v altaserver-test:/data altaserver:test --urls https://0.0.0.0:2586 --own-certificate
```

This test serves HTTPS with a certificate of the Server's own, since no proxy stands in front of it. `--build-arg SERVER_VERSION=4.5.4` starts from a given Server version instead of the latest.

CodeAlta Server is © Alexandre Mutel, under the BSD 2-Clause license: see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
