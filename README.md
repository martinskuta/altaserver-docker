# altaserver-docker

Runs [CodeAlta Server](https://codealta.io/docs/fleet/) in a container on a Synology NAS: a GitHub workflow builds the image to `ghcr.io/martinskuta/altaserver` for amd64 and arm64, and two Portainer stacks run the Server and Watchtower.

The image holds the .NET runtime and a starting copy of the Server. The Server then updates itself in its data folder, with a database backup and a rollback; Watchtower replaces the container only when the .NET runtime image changes ([why](docs/adr/0001-server-updates-itself-in-the-data-root.md)). The words used here are in [GLOSSARY.md](GLOSSARY.md).

## 1. Publish the image

1. Push to `main`. The **Build image** workflow (`.github/workflows/build.yml`) builds and pushes `:latest` and a dated tag such as `:20261207`. Run it by hand from the **Actions** tab at any time.
2. After the first build, open **Packages > altaserver > Package settings > Change visibility** on your GitHub profile and make it **Public**, so the NAS pulls it without a token. It holds nothing of yours.

Every Sunday the workflow checks the `mcr.microsoft.com/dotnet/aspnet:10.0` image and rebuilds only when it changed. GitHub turns scheduled workflows off in a public repository after 60 days without a commit and sends you an email first: turn it on again from the **Actions** tab, or push anything.

## 2. Prepare the NAS

1. In **File Station**, create `/volume1/docker/altaserver/data`, signed in as the DSM user that should own the Server's files.
2. Over SSH, `id <that-user>` gives its numbers, such as `uid=1026(martin) gid=100(users)`. Put them in the `user:` line of the stacks (`"1026:100"`). The container never runs as root.

## 3. Deploy the stacks

In **Portainer > Stacks > Add stack**:

1. Name it `altaserver` and paste [stacks/altaserver-claim.yml](stacks/altaserver-claim.yml), with the `user:` of step 2. This first version serves only to claim the Server (step 4).
2. Name it `watchtower` and paste [stacks/watchtower.yml](stacks/watchtower.yml). It replaces only containers labelled `com.centurylinklabs.watchtower.enable=true`, every day at 04:00, and deletes the old images.

The Server listens on `https://<nas>:2586` with a certificate of its own, which every device pins.

## 4. Claim the Server

Until it has an owner, the Server accepts its setup code only from its own loopback address, which a request from another computer to a container never comes from. The claim stack puts a TCP relay in front of it, inside the container's network, so that the claim reaches it as local; it stays only for the claim, because every caller looks local through it.

1. In the console of the `altaserver` container in Portainer (or `docker exec -it altaserver sh` over SSH):

   ```sh
   altaserver status --data-root /data
   altaserver setup-code --data-root /data
   ```

   `status` prints the pin, `Certificate: sha256:…`. The setup code works for 30 minutes; `setup-code` prints a new one after that.
2. In CodeAlta Desktop, open **Settings > Fleet > Server > Create my server… > It runs already**, give the address `https://<nas>:2586#pin=sha256:…` and the setup code, and keep the recovery key it shows at the end. Give the address your devices will use from everywhere: the NAS's Tailscale name if you [reach it from outside](#reach-it-from-outside), else its LAN IP. CodeAlta keeps the address you claim with and documents no way to change it.
3. In **Portainer > Stacks > altaserver > Editor**, replace the stack with [stacks/altaserver.yml](stacks/altaserver.yml) (same `user:`), turn on **Prune services** so that the relay goes, and click **Update the stack**. The address and the pin stay the same; the Server sees the real addresses of its callers again, for its limits and its audit log.

## Updates

- **Server updates**: set the policy on the card of the Server in **Settings > Fleet > Server** (**Updates**), or update all machines at once from there. The Server keeps its versions in `versions/` of its data folder, so they survive a new container.
- **Image updates**: the workflow and Watchtower above; nothing to do.

## Reach it from outside

Install **Tailscale** from the DSM Package Center and sign the NAS in to your tailnet, before you claim the Server: its address is then `https://<nas>.<tailnet>.ts.net:2586#pin=sha256:…`, reached at home and away by every device on the tailnet, with no router port and no change to the stack.

## Backups

The data folder holds the database, the `keys/` that open its secrets, the certificate devices pin, and the installed Server versions.

- Turn on **Snapshot Replication** for the shared folder that holds it: a Btrfs snapshot is taken at one instant, which the database recovers from, unlike a copy made file by file while it writes.
- Keep **Hyper Backup** of `/volume1/docker/altaserver/data` for copies off the NAS.
- Always restore `keys/` with the database it belongs to: the database's secrets open only with that key ring.

## Build and test locally

```sh
docker build -t altaserver:test .
docker run --rm -p 2586:2586 -v altaserver-test:/data altaserver:test --urls https://0.0.0.0:2586 --own-certificate
```

`--build-arg SERVER_VERSION=4.5.4` starts from a given Server version instead of the latest.

CodeAlta Server is © Alexandre Mutel, under the BSD 2-Clause license: see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
