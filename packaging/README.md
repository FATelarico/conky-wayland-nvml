# Building and packaging Conky Wayland / NVML

The scripts in `packaging/` allow for building Conky and packaging it as a
`deb` file without installing the executable on the system.

## Build dependencies

On Debian Testing, install:

```sh
sudo apt update
sudo apt install build-essential git cmake ninja-build pkg-config \
    gperf gettext liblua5.4-dev libcairo2-dev libpango1.0-dev \
    libwayland-dev libwayland-bin wayland-protocols dpkg-dev
```

The NVIDIA driver provides the NVML runtime library (`libnvidia-ml.so.1`).
The CUDA toolkit is not required.

> [!NOTE]
>
> Zstd compression requires CPack 3.22 or later and `dpkg` 1.21.18 or later.
> Setting the compression level (10) requires CPack 4.3 or later.

## Building

Clone the fork using the branch corresponding to the intended release
(e.g., `release/1.27.0`):

```sh
git clone --recurse-submodules --branch release/1.27.0 \
    https://github.com/FATelarico/conky-wayland-nvml.git
cd conky-wayland-nvml
```

If the repository is already cloned, check out the intended branch and run
`git submodule update --init --recursive`.

From the root of the repository, build and verify:

```sh
./packaging/build.sh
./build/src/conky --version
./build/src/conky --doctor
```

The CMake configuration is maintained in [`build.sh`](build.sh). It uses
`MinSizeRel`, enables `BUILD_WAYLAND` and `BUILD_NVIDIA_NVML`, disables
`BUILD_X11` and `BUILD_NVIDIA` (XNVCtrl), and sets the installation prefix
to `/usr`.

The default number of parallel compilation jobs is 6 (override using, e.g.,
`JOBS=12 ./packaging/build.sh`).

> [!TIP]
>
> For stable releases, build from the corresponding release branch with
> `-DRELEASE=ON` in `build.sh`. Use separate build directories when switching
> between development and release branches.

### Older NVML APIs

The changes in `src/data/hardware/nvidia_nvml.cc` disable the newer
`nvmlDeviceGetTemperatureV` and `nvmlDeviceGetMarginTemperature` paths,
retaining the legacy temperature fallbacks.

The workaround is already included in the fork and does not require
additional CMake flags.

## Packaging

The package metadata and compression settings are maintained in
[`CPackLocal.cmake`](CPackLocal.cmake). After testing the build, run:

```sh
./packaging/package.sh
```

The `deb` file and its SHA-256 checksum are generated under `packages/`.
For the initial release, inspect and verify using:

```sh
pkg=conky-wayland-nvml_1.27.0-1+wayland.nvml1_amd64.deb
(cd packages && sha256sum -c "$pkg.sha256")
dpkg-deb -I "packages/$pkg"
dpkg-deb -c "packages/$pkg"
sudo apt install --simulate "./packages/$pkg"
```

If the proposed changes are acceptable, install using
`sudo apt install "./packages/$pkg"`.

> [!NOTE]
>
> Do not run `cmake --install`. The executable at `/usr/bin/conky` should
> be managed by `apt` / `dpkg`.

## Configuration

Copy the [example configuration](../config/conky.conf.example) and test:

```sh
mkdir -p ~/.config/conky
cp -i config/conky.conf.example ~/.config/conky/conky.conf
conky --check-config -c ~/.config/conky/conky.conf
conky -c ~/.config/conky/conky.conf
```

Adjust the network interface, temperature sensor, storage paths and monitor
connector to match your system. For explicit monitor selection, pass
`--display HDMI-A-2`, replacing the output name if necessary.

### Automatic startup

Create the login wrapper and the XDG autostart entry:

```sh
mkdir -p ~/bin ~/.config/autostart
cat > ~/bin/start-conky.sh <<'EOF'
#!/bin/sh
sleep 5
exec /usr/bin/conky -d -c "$HOME/.config/conky/conky.conf"
EOF
chmod +x ~/bin/start-conky.sh

cat > ~/.config/autostart/conky.desktop <<EOF
[Desktop Entry]
Type=Application
Name=Conky
Exec=$HOME/bin/start-conky.sh
Terminal=false
EOF
```

The wrapper uses the monitor selected in the configuration. Stop the previous
Conky instance before testing `~/bin/start-conky.sh`.

## Rebuilding and updating

For new builds against the same upstream release, increment
`CPACK_DEBIAN_PACKAGE_RELEASE` in `CPackLocal.cmake` (e.g.,
`1+wayland.nvml2`) and rerun the build and packaging scripts.

Keep `build/` and `packages/` out of Git. Publish the package, its checksum
and the complete corresponding source, including required submodules and
build scripts, with the release.

## Troubleshooting

| Error | What to check |
| --- | --- |
| `Could NOT find Wayland` | Install `libwayland-dev`. |
| `Expected BUILD_NVIDIA=OFF` | Use the updated `package.sh` (CMake may store `false`). |
| Package version mismatch | Check the release branch, `RELEASE` flag and `CPackLocal.cmake`. |
| Package already exists | Archive the previous package or increment the build revision. |
| Invalid `nvidiabar` argument | Use metric-first syntax, e.g., `${nvidiabar gpuutil 5,0 0}`. |
