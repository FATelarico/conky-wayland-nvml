# conky-wayland-nvml

<div align="right">
  <a href="#installation">
    <img src="https://img.shields.io/endpoint?url=https%3A%2F%2Ffatelarico.eu%2Fconky-wayland-nvml%2Fapt%2Fbadge.json" alt="APT package version" />
  </a>
  <a href="https://fatelarico.eu/conky-wayland-nvml/apt/conky-wayland-nvml.asc">
    <img src="https://img.shields.io/badge/GPG-Signed-lightblue?logo=gnuprivacyguard&labelColor=grey" alt="GPG signed repository" />
  </a>
  <br />
  <a href="https://www.debian.org/devel/testing">
    <img src="https://img.shields.io/badge/Channel-Testing-A80030?logo=debian&labelColor=grey" alt="Debian Testing" />
  </a>
  <a href="https://www.debian.org/ports/amd64/">
    <img src="https://img.shields.io/badge/architecture-amd64-purple?labelColor=grey" alt="AMD64 architecture" />
  </a>
</div>

</br><div align="center">

<img width="720" alt="Logo" src="https://github.com/user-attachments/assets/8e9ebd8d-4b92-4b65-8443-7b982b13ef63" />

</div></br>

An unofficial, lightweight build of [Conky](https://github.com/brndnmtthws/conky) for Debian for:

1. native Wayland rendering; and
2. Better GPU monitoring through NVIDIA Management Library (NVML).

This fork consists of a reproducible building and packaging configuration to install this version of Conky through `apt` rather than running the AppImage.
It was developed for the COSMIC desktop environment, but it is not specific to it.

## Features

- Native Wayland rendering, X11 support is disabled.
- Desktop widgets use the Wayland layer-shell protocol.
- Allows for explicit monitor selection on multi-monitor setups (current Debian-distributed package lacks this feature).
- Native NVIDIA GPU monitoring through NVML (current Debian-distributed package relies on `XNVCtrl`).
- Compatibility workaround for older temperature APIs in NVML.
- Using shared system libraries and stripping some features, the executable is smaller than both the Debian-distributed package and the official AppImage.
- A single-panel example configuration for CPU, GPU, memory, storage and network monitoring.




> [!NOTE]
>
> Instead of XZ, the `deb` file is packaged using zstd, thus requiring also `dpkg` v 1.21.18 or later.




## Compatibility

The custom build has been build and ran on Debian Testing (arch: `amd64`) with COSMIC and a NVIDIA GeForce GPU.
Other Wayland compositors supporting layer-shell should also work, but only KDE on Wayland was tested.

The packaged executable depends on the system libraries and NVIDIA driver runtime.

## Installation

Download the appropriate `.deb` package from the
[Releases](https://github.com/FATelarico/conky-wayland-nvml/releases) page.

The packages are named:

```text
conky-wayland-nvml_<UPSTREAM_VERS>-1+wayland.nvml<BUILD_VERS>_amd64.deb
```

where:

* `UPSTREAM_VERS` is the corresponding Conky version (e.g., 1.27.0);
* `BUILD_VERS` is the number of the build ran against the upstream.

From the directory containing the downloaded package, installation and verify:

```sh
sudo apt install ./conky-wayland-nvml_*_amd64.deb
conky --version
conky --doctor
```

The package is intended to replace existing conflicting Conky packages (`conky-all`, `conky-cli`, and `conky-std`) installing executable at `/usr/bin/conky`.


## Configuration

The example configuration is maintained separately from the executable. To use it, run:

```sh
cp  config/conky.conf.example ~/.config/conky/conky_test.conf
```




> [!TIP]
>
> Remember, djust the network interface, temperature sensor, storage paths and monitor connector to match your system




Start Conky using the configuration:

```sh
conky -c ~/.config/conky/conky_test.conf
```

To explicitly select a monitor, use its Wayland output name. For example:

```sh
conky --display HDMI-A-2 -c ~/.config/conky/conky.conf
```

For automatic startup, configuration details and troubleshooting, see the
[complete setup guide](packaging/README.md).

## Building and packaging

For the build dependencies and the flags to enable older-API compatibility in NVML as well as CMake and CPack configuration see `packaging/REAMDE.md`.

## Upstream and licensing

This project is an unofficial fork of [`brndnmtthws/conky`](https://github.com/brndnmtthws/conky). It does not replace upstream Conky or the official Debian packages.

The upsteam README remains available as `./README.upstream.md`, together with the associated license files (`LICENSE.md`, `LICENSE.BSD`) and the copyright notices (`AUTHORS`).
The modified source and build instructions are maintained in this repository.

Issues specific to this build or its packaging should be reported to this fork.
General Conky issues should be reported to the upstream project as appropriate.
