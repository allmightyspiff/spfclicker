# SPF Clicker

A 2D sci-fi clicker / incremental game built with **Godot Engine 4.7.2**, targeting **Web (HTML5 / WebGL 2)** and **Mobile (Android / iOS)** in a portrait layout.

---

## Requirements

| Tool | Version | Notes |
| --- | --- | --- |
| [Godot Engine](https://godotengine.org/download) | **4.7.2.stable** (standard, non-.NET) | The project is GDScript-only. |
| Godot Export Templates | **4.7.2.stable** | Only needed to build Web / Android exports. |
| Python 3 | 3.8+ | Optional — any static file server for testing Web builds locally. |
| Git | any | To clone the repository. |

> Using a different Godot version may re-import assets or rewrite scene files. Please stick to 4.7.2 so diffs stay clean.

---

## Project Setup

1. **Clone the repository**

   ```bash
   git clone https://github.com/allmightyspiff/spfclicker.git
   cd spfclicker
   ```

2. **Install Godot 4.7.2**

   Download it from the [Godot download archive](https://godotengine.org/download/archive/) and make sure the binary is on your `PATH` as `godot` (the test and verify scripts expect that name):

   ```bash
   godot --version
   # 4.7.2.stable.official...
   ```

3. **Import the project**

   - **Editor:** Launch Godot, click **Import**, and select the `project.godot` file in the repository root. The first open will import all textures and audio (this creates the git-ignored `.godot/` folder).
   - **Command line:** Alternatively, warm the import cache headlessly:

     ```bash
     godot --headless --path . --import --quit
     ```

4. **Run the game**

   Press **F5** (Run Project) in the editor, or from the terminal:

   ```bash
   godot --path .
   ```

   The main scene is `res://scenes/main_menu.tscn`.

### Project layout

```
project.godot       Engine configuration (autoloads, display, renderer)
scenes/             Declarative .tscn scenes (main menu, game scene)
scripts/            GDScript gameplay code (GameManager autoload, UI, enemies, infra, tech)
data/               Data-driven JSON definitions (resources, tech tree, infrastructure, enemies)
shaders/            canvas_item .gdshader effects (must be WebGL 2 compatible)
textures/ audio/    Art and sound assets
tests/              Headless unit & integration test suite
.github/workflows/  CI (verify + tests) and export pipelines
```

### Running the tests

The project ships with a headless test suite and a project verifier:

```bash
./tests/run_tests.sh
.agents/plugins/spf-clicker-dev/scripts/verify_project.sh
```

Both are also run automatically by GitHub Actions (`.github/workflows/ci.yml`) on pushes and pull requests to `main`.

---

## Building for the Web

Godot exports the game as a static website (`index.html` + `.wasm` + `.pck` + JS) that can be hosted on any static web host.

### 1. Install the export templates

In the editor: **Editor → Manage Export Templates → Download and Install** (version 4.7.2.stable).

Or download `Godot_v4.7.2-stable_export_templates.tpz` from the download archive and install it via **Manage Export Templates → Install from File**.

### 2. Create a `Web` export preset (one-time)

1. Open **Project → Export…**
2. Click **Add… → Web**.
3. Name the preset exactly **`Web`** (the CI export workflow looks for this name).
4. Recommended options:
   - **Export Path:** `build/web/index.html`
   - **Variant → Thread Support:** **Off** — single-threaded builds don't require cross-origin isolation headers, so they work on GitHub Pages, itch.io, and most simple hosts.
   - **VRAM Texture Compression:** enable **For Desktop** and **For Mobile** so the build runs on phones as well as desktop browsers.
   - **Progressive Web App:** optional; enable if you want "Add to Home Screen" support.
5. Close the dialog. Godot writes the preset to `export_presets.cfg` — **commit this file** so CI and other developers can export too.

> Web exports always use the **Compatibility (WebGL 2)** renderer. Any shader or effect added to the project must work under `gl_compatibility`.

### 3. Export the build

**From the editor:** **Project → Export… → Web → Export Project…**, choose `build/web/index.html`, and uncheck *Export With Debug* for a release build.

**From the command line:**

```bash
mkdir -p build/web
godot --headless --path . --export-release "Web" build/web/index.html
```

### 4. Test the build locally

Browsers will not load a Godot web build from `file://` — serve it over HTTP:

```bash
cd build/web
python3 -m http.server 8000
```

Then open <http://localhost:8000>. Alternatively, use the **Remote Debug / Run in Browser** button (the HTML5 icon at the top-right of the editor) to launch a local test server automatically.

### 5. Deploy to a website

Upload the **entire contents** of `build/web/` to your host. Common options:

- **GitHub Pages / Netlify / Cloudflare Pages / any static host:** publish the `build/web` folder as the site root.
- **itch.io:** zip the contents of `build/web/` (with `index.html` at the zip root), upload it as an HTML project, and set the viewport to a portrait size such as `540×960`.

Hosting tips:

- Serve `.wasm` files with the `application/wasm` MIME type (most hosts do this by default).
- If you enable **Thread Support**, the server **must** send these headers or the game will not start:

  ```
  Cross-Origin-Opener-Policy: same-origin
  Cross-Origin-Embedder-Policy: require-corp
  ```

- Save data is stored in the browser's IndexedDB (`user://`), so progress persists per browser/domain.

### Automated Web builds (GitHub Actions)

`.github/workflows/export.yml` exports the `Web` preset and uploads `build/web` as the `spf-clicker-web` artifact. It runs when:

- a tag matching `v*` is pushed (e.g. `git tag v0.1.0 && git push origin v0.1.0`), or
- it is started manually from the **Actions** tab (**Export Builds → Run workflow**, target `web`).

The workflow requires `export_presets.cfg` with a preset named `Web` to be committed.

---

## Deploying as a Container (`spifdotcom`)

SPF Clicker includes a lightweight, non-root Nginx container (`nginxinc/nginx-unprivileged:1.27-alpine`) that serves the pre-exported `build/web/` output directly under the fixed subpath **`/spf-clicker/`** on port **`2088`**.

| Setting | Value |
| --- | --- |
| Base image | `nginxinc/nginx-unprivileged:1.27-alpine` |
| Runtime user | UID `101` (non-root) |
| Port | `2088` |
| Served path | `/spf-clicker/` (`/spf-clicker` redirects `301` → `/spf-clicker/`) |
| Healthchecks | `GET /healthz` and `GET /spf-clicker/healthz` → `200 ok` |
| Build input | Pre-exported `build/web/` (no Godot required inside Docker) |

### 1. Build and run locally

Using the helper script (exports `build/web/` with Godot and builds the image with `docker` or `podman`):

```bash
./deploy/build_web_container.sh
```

Or if `build/web/` is already exported:

```bash
./deploy/build_web_container.sh --skip-export
# or directly:
docker build -t spf-clicker:latest .
# or with Docker Compose:
docker compose up --build
```

Then open <http://localhost:2088/spf-clicker/>.

### 2. Integrating into `spifdotcom`

Add the service to `spifdotcom`'s Compose stack (referencing either a locally built `spf-clicker:latest` image or a registry image built from your exported `build/web/` artifact):

```yaml
services:
  spf-clicker:
    image: spf-clicker:latest
    restart: unless-stopped
    read_only: true
    tmpfs:
      - /tmp
      - /var/cache/nginx
    healthcheck:
      test: ["CMD", "wget", "-qO-", "http://127.0.0.1:2088/healthz"]
      interval: 30s
      timeout: 3s
      retries: 3
```

Because the container serves directly under `/spf-clicker/`, forward requests **without stripping the path prefix**. Example Nginx reverse-proxy snippet:

```nginx
location = /spf-clicker {
    return 301 /spf-clicker/;
}

location /spf-clicker/ {
    proxy_pass http://spf-clicker:2088;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```

---

## License

See [LICENSE](LICENSE).
