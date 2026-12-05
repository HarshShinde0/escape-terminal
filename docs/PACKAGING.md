# Packaging, GPG signing, and GitHub Pages hosting

This project builds packages for all supported Linux and Unix architectures (`all`/`noarch`/`any`) and hosts signed APT/RPM repositories and release tarballs on **GitHub Pages** for free.

## 1. Local builds

```bash
make check      # syntax checks plus offline and online test suites
make tarball    # build/escape-terminal-1.0.0.tar.gz + build/SHA256SUMS
make deb        # build/escape-terminal_1.0.0_<host-arch>.deb
make deb-all    # build separate .deb packages for amd64, arm64, armhf, i386, riscv64, ppc64el, s390x
make rpm        # build/escape-terminal-1.0.0-1.noarch.rpm (Fedora/RHEL/openSUSE)
make apt-repo   # build/apt-repo/ (per-arch binary-<arch>/Packages indexes)
make rpm-repo   # build/rpm-repo/ (requires createrepo_c)
make pages      # build/gh-pages/ (static site + apt/ + releases/)
```

On Arch Linux:

```bash
cd packaging/arch
makepkg -si
```

## 2. GPG signing setup (one-time)

APT and DNF verify repository metadata against your GPG key. Keep the private
key offline and in GitHub Secrets; only the public key (`key.asc`) is published.

1. Generate a signing key (RSA 4096):

   ```bash
   bash packaging/setup-gpg.sh --name "Your Name" --email "you@example.com"
   ```

2. Base64-encode the private key for CI (never commit this output):

   ```bash
   gpg --armor --export-secret-keys KEYID | base64 -w 0
   ```

   On macOS, `base64` wraps lines by default; pass `-b 0` instead of `-w 0`.

3. In your GitHub repository go to **Settings -> Secrets and variables -> Actions**
   and add:
   - `GPG_PRIVATE_KEY`: the single-line base64 string from step 2
   - `GPG_KEY_ID`: your key ID (shown by `setup-gpg.sh`)
   - `GPG_PASSPHRASE`: the key passphrase (omit if created without one)

## 3. Enable GitHub Pages (free hosting)

1. In your GitHub repository go to **Settings -> Pages** and set **Source** to **GitHub Actions**.
2. Go to **Settings -> Environments -> `github-pages`** and under **Deployment branches and tags**, add a **Tag** rule for `v*` (or allow **All branches and tags**), then save.
3. Push a version tag to run `.github/workflows/release.yml`:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

The workflow runs `make check`, builds `.deb`, `.rpm`, and `.tar.gz`, signs the
APT and RPM repositories plus `SHA256SUMS`, publishes a GitHub Release, and
deploys `build/gh-pages/` to `https://harshshinde0.github.io/escape-terminal/`.

## 4. End-user installation from GitHub Pages

### Ubuntu / Debian / Kali Linux (all architectures)

```bash
curl -fsSL https://harshshinde0.github.io/escape-terminal/key.asc \
  | sudo gpg --dearmor -o /etc/apt/keyrings/escape-terminal.gpg
echo "deb [signed-by=/etc/apt/keyrings/escape-terminal.gpg] https://harshshinde0.github.io/escape-terminal/apt stable main" \
  | sudo tee /etc/apt/sources.list.d/escape-terminal.list
sudo apt update
sudo apt install escape-terminal
```

### Fedora / RHEL / Rocky / openSUSE

```bash
curl -fsSL https://harshshinde0.github.io/escape-terminal/rpm/escape-terminal.repo \
  | sudo tee /etc/yum.repos.d/escape-terminal.repo
sudo dnf install escape-terminal
```

### Other Linux / Unix / macOS / FreeBSD / OpenBSD

```bash
curl -fsSL https://harshshinde0.github.io/escape-terminal/releases/escape-terminal-1.0.0.tar.gz -o escape-terminal.tar.gz
tar -xzf escape-terminal.tar.gz
cd escape-terminal-1.0.0
./install.sh
```
