# altaserver-docker

Runs CodeAlta Server in a container on a home NAS, built and published from this repository.

## Language

**Server**:
The CodeAlta Server (`altaserver`) that coordinates the fleet.
_Avoid_: altaserver container, app

**Claim**:
Becoming the owner of a Server that has none, with its one-time setup code.
_Avoid_: setup, registration, enrollment

**Server version**:
The release of the Server that runs, chosen by the Server itself and kept in the Data root.
_Avoid_: image version, tag

**Image**:
The container image this repository publishes: the .NET runtime and a starting copy of the Server.
_Avoid_: container, package

**Data root**:
The folder that holds everything the Server keeps: its database, keys, certificate, logs and installed Server versions.
_Avoid_: data folder, volume, `/data`

**Server update**:
A change of Server version, made by the Server into its Data root, with a database backup and a rollback.
_Avoid_: self-update, upgrade

**Image update**:
A rebuild of the Image for a new .NET runtime or base system, applied by replacing the container.
_Avoid_: Watchtower update, server update
