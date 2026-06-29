# BirdVirus OS

BirdVirus OS is a **benign Ubuntu remix** project. The name is branding only: no malware, spyware, or destructive behavior is included.

This repo contains the first real Ubuntu modification layer:

- custom BirdVirus wallpaper from the web
- GNOME wallpaper defaults
- `/etc/os-release` branding overlay
- ISO remaster build script
- optional GitHub Actions workflow so a more powerful cloud runner can build the ISO for you

Default base: **Ubuntu 24.04.4 Desktop amd64**. You can change this later in `birdvirus.conf`.

## Quick build in the cloud

1. Create a GitHub repository and upload this folder's contents.
2. Open the **Actions** tab.
3. Run **Build BirdVirus OS ISO** manually.
4. Download the resulting ISO artifact.

## Local build, if you have a Linux build machine

Requirements: Ubuntu/Debian host, ~15 GB free disk, sudo/root.

```bash
cd BirdVirusOS
sudo ./scripts/build-iso.sh
```

The finished ISO will be written to `out/`.

## Notes

This is a remastered Ubuntu ISO, not a from-scratch Linux distribution. It modifies the official Ubuntu Desktop ISO by unpacking it, applying an overlay, rebuilding SquashFS, and generating a new bootable ISO.
