# How to Trigger a V2 Build Script Using the `v2-migration` Branch (Beginner Guide)

This guide shows you, step by step, how to run a **V2 build script** (for example `n/numba/numba.sh`) through the **Currency Build V2** GitHub Actions workflow, using the code on the `v2-migration` branch.

No prior GitHub Actions experience is needed.

---

## 1. The Big Picture

| Term | Meaning |
|------|---------|
| **V2 build script** | A package build script (e.g. `n/numba/numba.sh`) that uses the shared templates in `v2-templates/`. It is paired with a `build_info.json` that has `"v2-enabled": true`. |
| **`v2-migration` branch** | The branch where packages are migrated to the V2 templates. The scripts you want to test live here. |
| **Currency Build V2** | The GitHub Actions workflow in `.github/workflows/currency-build-v2.yaml`. You start it manually. |
| **PowerCore** | The build engine the workflow installs on the runner. It reads a CSV describing the package, builds it, and produces the wheel or artifact. |
| **Runner** | The ppc64le (Power) machine GitHub uses to run the job. |

What happens when you click **Run workflow**:

```mermaid
flowchart TD
    A[You click Run workflow on v2-migration] --> B[build_info: validate package_json, pick runner]
    B --> C[prepare_shared_artifacts: download grype, scancode, PowerCore wheels, config]
    C --> D{Package type?}
    D -->|python| E[wheel_build_ubi9 / ubi10 _pyXYZ jobs]
    D -->|other languages| F[build_package_ubi9 / ubi10]
    E --> G[Scans and license extraction]
    F --> G
    G --> H{build_docker = true?}
    H -->|yes| I[build_docker and image_scanner]
    H -->|no| J[cleanup_artifacts]
    I --> J
    J --> K[v2_final_summary]
```

---

## 2. Prerequisites

1. **A GitHub account** with access to the repository you will run on (see section 3).
2. **Write (or Actions) permission** on that repository. Without it you will not see the **Run workflow** button.
3. **The package and version you want to build.** Look at its folder, for example `n/numba/`:
   - `build_info.json` should contain `"v2-enabled": true`.
   - The script named in `"build_script"` (e.g. `numba.sh`) should exist.
4. **A PowerCore version string** (the `powercore_version` input). It is the version of the PowerCore wheel stored in the COS bucket. If you don't know which one to use, ask your team lead.
5. **Repository secrets already configured** by an admin. You do not enter these yourself. The workflow reads:
   - `GHA_CURRENCY_SERVICE_ID_API_KEY_V2`
   - `SM_INSTANCE_ID`
   - `SM_SECRET_ID`

---

## 3. Which Repository?

Check your remotes with `git remote -v`:

| Remote | URL | Use it for |
|--------|-----|------------|
| `origin` | `https://github.com/pkalligudda-ibm/build-scripts` | Your personal fork. |
| `upstream` | `https://github.com/ppc64le/build-scripts` | The official repository. |

Both have a `v2-migration` branch. Run the workflow in the repository where **your changes are pushed**. A fork also needs the secrets and a ppc64le runner. If it doesn't have them, run on the official repo.

---

## 4. Step-by-Step: Trigger the Build from the GitHub Web UI

### Step 1: Make sure `v2-migration` contains what you want to test

If you changed a build script locally, push it to `v2-migration` first:

```bash
git checkout v2-migration
git pull origin v2-migration
# ... edit n/numba/numba.sh or n/numba/build_info.json ...
git add n/numba/
git commit -m "fix(numba): update build script"
git push origin v2-migration
```

The workflow checks out the branch you pick in step 4, so only **pushed** changes are used.

### Step 2: Open the Actions tab

1. Go to the repository on GitHub.
2. Click the **Actions** tab.
3. In the left sidebar, click **Currency Build V2**.

> If **Currency Build V2** is not listed, the workflow file is probably not on the repository's default branch. GitHub only lists manually triggered workflows that exist on the default branch. Ask an admin.

### Step 3: Click "Run workflow"

On the right side of the page, click the **Run workflow** drop-down. A form opens.

### Step 4: Select the branch

At the top of the form, set **Use workflow from** to:

```
Branch: v2-migration
```

This is the most important step. It tells GitHub to run the `v2-migration` code.

### Step 5: Fill in the form (with examples)

#### Field reference

| Field | What to enter | Required? |
|-------|---------------|-----------|
| **package_json** | A single-line JSON object describing the package (see section 5). | Yes |
| **v2_enabled** | `true` runs the V2 build script via PowerCore. | Yes (default `true`) |
| **trigger_all_python_builds** | `false` builds only the Python version in `package_json`. `true` builds every Python version for the chosen UBI. | Yes (default `false`) |
| **build_docker** | `true` also builds and scans a Docker image. | Yes (default `false`) |
| **powercore_version** | PowerCore wheel version to install. | Yes |
| **unique_id** | Any label that helps you find your run. It appears in the run name. | No (default `None`) |
| **icr_image_tag** | Overrides the PowerCore container image tag. Leave blank unless told otherwise. | No |
| **large-runner-label** | Pick a bigger runner for heavy builds. Leave blank for the default. | No |

In the examples below, `<POWERCORE_VERSION>` stands for the version your team gives you. Replace it with the real value.

#### Example A: Basic Python wheel (numba, Python 3.12, UBI 9)

The most common case: build one wheel for one Python version.

| Field | Value |
|-------|-------|
| Use workflow from | `v2-migration` |
| package_json | `{"package_name":"numba","package_version":"0.62.0","technology":"python","technology_version":"3.12","ubi_version":"ubi9"}` |
| v2_enabled | `true` |
| trigger_all_python_builds | `false` |
| build_docker | `false` |
| powercore_version | `<POWERCORE_VERSION>` |
| unique_id | `numba-test-1` |
| icr_image_tag | *(blank)* |
| large-runner-label | *(blank)* |

Result: only the `wheel_build_ubi9_py312` job runs. Run name: `Currency Build V2 — numba 0.62.0 (ID: numba-test-1)`.

#### Example B: Same package on UBI 10 with Python 3.13

Only `package_json` changes:

```json
{"package_name":"numba","package_version":"0.62.0","technology":"python","technology_version":"3.13","ubi_version":"ubi10"}
```

Keep the other fields as in Example A. Result: only `wheel_build_ubi10_py313` runs.

#### Example C: Build wheels for all Python versions

Use this to check that a package builds on every supported Python version.

| Field | Value |
|-------|-------|
| package_json | `{"package_name":"numba","package_version":"0.62.0","technology":"python","technology_version":"3.12","ubi_version":"ubi9"}` |
| trigger_all_python_builds | `true` |
| unique_id | `numba-all-py` |

Result: with `ubi9` (or blank), the jobs for Python 3.11, 3.12, 3.13 and 3.14 all run in parallel. With `"ubi_version":"ubi10"`, the jobs for 3.12, 3.13 and 3.14 run. When this is `true`, the `technology_version` in `package_json` is not used to pick jobs, but keep it filled in anyway.

#### Example D: A different numba version

The `package_version` is passed to the build script as its first argument (`$1`), and `build_info.json` has an entry for each supported version. For numba 0.61.2:

```json
{"package_name":"numba","package_version":"0.61.2","technology":"python","technology_version":"3.12","ubi_version":"ubi9"}
```

Use a version that the package's `build_info.json` lists. Check how the upstream tag is written. Some projects use a `v` prefix (for example `v0.8.0`) and some do not.

#### Example E: A non-Python package (for example Node.js)

For non-Python packages, `technology_version` is not needed. The workflow runs `build_package_ubi9` (or `build_package_ubi10`) instead of a wheel job.

```json
{"package_name":"my-node-pkg","package_version":"1.2.3","technology":"node","ubi_version":"ubi9"}
```

| Field | Value |
|-------|-------|
| package_json | the JSON above |
| trigger_all_python_builds | `false` (ignored for non-Python) |
| build_docker | `false` |
| unique_id | `node-test-1` |

For UBI 10, use `"ubi_version":"ubi10"`.

#### Example F: Build a Docker image too

Same as Example A, but set:

| Field | Value |
|-------|-------|
| build_docker | `true` |
| unique_id | `numba-docker-1` |

Result: after the wheel build, the `build_docker` and `image_scanner` jobs also run. The image is named `icr.io/ppc64le-oss/numba-ppc64le:0.62.0`. This only makes sense when the package has a Dockerfile or the workflow can build one for it, so check with your team first.

#### Example G: Heavy package that needs a bigger runner

Same as Example A, but set:

| Field | Value |
|-------|-------|
| large-runner-label | `ubuntu-24.04-ppc64le-2xlarge-p10` |
| unique_id | `numba-big-1` |

The dropdown offers `ubuntu-24.04-ppc64le-p10`, `ubuntu-24.04-ppc64le-2xlarge-p10` and `ubuntu-24.04-ppc64le-4xlarge-p10`. If `build_info.json` has `"resource_class": "medium"` or `"heavy"` and you leave the label blank, the workflow upgrades to the 2xlarge runner automatically. A runner you request explicitly is never lowered. The `resolve-runner.sh` script notes that there is no 4xlarge runner, so prefer 2xlarge.

#### Example H: Testing a custom PowerCore image

Add an image tag only if you were given one:

| Field | Value |
|-------|-------|
| icr_image_tag | `my-custom-tag` |
| unique_id | `numba-icr-test` |

#### Quick reference: the values you will use most

| Goal | package_json differences | trigger_all_python_builds | build_docker | large-runner-label |
|------|--------------------------|---------------------------|--------------|--------------------|
| One wheel, UBI 9 | `"ubi_version":"ubi9"`, one `technology_version` | `false` | `false` | blank |
| One wheel, UBI 10 | `"ubi_version":"ubi10"`, one `technology_version` | `false` | `false` | blank |
| All Python versions | any `technology_version` | `true` | `false` | blank |
| Non-Python package | `"technology":"node"` (or go, java, ...) | `false` | `false` | blank |
| With Docker image | as needed | as needed | `true` | blank |
| Heavy build | as needed | as needed | as needed | `ubuntu-24.04-ppc64le-2xlarge-p10` |

### Step 6: Click the green "Run workflow" button

Wait a few seconds and refresh the page. A new run appears at the top of the list, named like:

```
Currency Build V2 — numba 0.62.0 (ID: numba-test-1)
```

Click it to watch the progress.

---

## 5. How to Write `package_json`

It is a single-line JSON object.

| Field | Required? | Example | Notes |
|-------|-----------|---------|-------|
| `package_name` | Yes | `"numba"` | Must match the folder under the first-letter folder (`n/numba/`). |
| `package_version` | Yes | `"0.62.0"` | Passed to the build script as `$1`. |
| `technology` | Yes | `"python"` | `python`, `node`, `go`, `java`, `ruby`, `php`, `r`, ... |
| `technology_version` | For Python | `"3.12"` | Python 3.11, 3.12, 3.13 or 3.14. |
| `ubi_version` | No | `"ubi9"` | `ubi9` or `ubi10`. Blank means `ubi9`. |
| `arch` | No | `"ppc64le"` | Defaults to `ppc64le`. |

**Common mistakes**

- Single quotes or a trailing comma. The input must be valid JSON, or `build_info` fails with `package_json is not valid JSON`.
- Missing `package_name`, `package_version` or `technology`. The run fails with `Required field missing in package_json`.
- A misspelled package name, so the folder cannot be found.

---

## 6. What Happens Next (Which Jobs Run)

| Your inputs | Jobs that run |
|-------------|---------------|
| python, `ubi9`, `3.12`, `trigger_all_python_builds: false` | `wheel_build_ubi9_py312` only |
| python, `ubi10`, `3.13`, `trigger_all_python_builds: false` | `wheel_build_ubi10_py313` only |
| python, `trigger_all_python_builds: true`, `ubi9` or blank | all UBI 9 wheel jobs (py311, py312, py313, py314) |
| python, `trigger_all_python_builds: true`, `ubi10` | all UBI 10 wheel jobs (py312, py313, py314) |
| not python | `build_package_ubi9` or `build_package_ubi10` |
| `build_docker: true` | adds `build_docker` and `image_scanner` |

Jobs that don't match are shown as **skipped**. That is normal.

Inside each build job the workflow:

1. Loads your parameters from the `build-info` artifact.
2. Installs the IBM Cloud CLI and PowerCore.
3. Starts the PowerCore workers.
4. Writes a CSV row into the PowerCore inbox. PowerCore picks it up and runs your build script.
5. Waits up to 180 minutes for the pipeline to finish.
6. Checks that the wheel or artifact exists, runs source, wheel and license scans, and uploads results.

Finally, `cleanup_artifacts` and `v2_final_summary` tidy up and summarize the run.

---

## 7. Checking the Result

1. Open your run in the **Actions** tab.
2. A green check on the build job (for example `wheel_build_ubi9_py312`) means success.
3. Click the job and expand these steps:
   - **Package build logs** shows the output of your build script.
   - **Verify V2 wheel was produced** confirms the wheel exists.
4. Open **v2_final_summary** for the overall result.
5. Scroll to the bottom of the run page, under **Artifacts**, to download uploaded files.

---

## 8. Troubleshooting

| Symptom | Likely cause | What to do |
|---------|--------------|------------|
| No **Run workflow** button | No write permission, or the wrong workflow is open. | Ask a repo admin for access. Check you are on **Currency Build V2**. |
| **Currency Build V2** not in the sidebar | The workflow file isn't on the default branch. | Ask an admin, or use a repo where it is. |
| `package_json is not valid JSON` | Typo in the JSON. | Validate it. Use double quotes only. |
| `Required field missing in package_json: ...` | A required field is missing. | Add `package_name`, `package_version` and `technology`. |
| `SM_INSTANCE_ID environment variable is required` or IAM token errors | Secrets are missing or invalid. | Ask an admin to check the three secrets (section 2). |
| Failed to download PowerCore wheel | The `powercore_version` doesn't exist. | Re-check the version with your team. |
| Your build job is skipped | `technology_version` or `ubi_version` doesn't match any job. | Compare with the table in section 6. |
| Build fails inside your package script | A problem in the script itself. | Read **Package build logs**, fix the script, push to `v2-migration`, run again. |
| Out of memory or time | The package needs a bigger machine. | Re-run with **large-runner-label** set to the 2xlarge runner (Example G). |
| Your change isn't picked up | It wasn't pushed, or the wrong branch was selected. | `git push origin v2-migration` and re-check **Use workflow from**. |

---

## 9. Optional: Trigger from the Command Line

With the [GitHub CLI](https://cli.github.com/) (`gh`) installed and logged in (`gh auth login`), you can skip the web form. This is Example A:

```bash
gh workflow run currency-build-v2.yaml \
  --repo ppc64le/build-scripts \
  --ref v2-migration \
  -f package_json='{"package_name":"numba","package_version":"0.62.0","technology":"python","technology_version":"3.12","ubi_version":"ubi9"}' \
  -f v2_enabled=true \
  -f trigger_all_python_builds=false \
  -f build_docker=false \
  -f powercore_version=<POWERCORE_VERSION> \
  -f unique_id=numba-test-1
```

Example C (all Python versions) differs only by:

```bash
  -f trigger_all_python_builds=true
```

Example G (bigger runner) adds:

```bash
  -f large-runner-label=ubuntu-24.04-ppc64le-2xlarge-p10
```

Use `--repo pkalligudda-ibm/build-scripts` to run on your fork. To watch the run:

```bash
gh run list --workflow=currency-build-v2.yaml --limit 5
gh run watch
```

---

## 10. Quick Checklist

- [ ] My change is committed and **pushed** to `v2-migration`
- [ ] `build_info.json` for my package has `"v2-enabled": true`
- [ ] I opened **Actions → Currency Build V2 → Run workflow**
- [ ] **Use workflow from** is set to **`v2-migration`**
- [ ] `package_json` is valid JSON with `package_name`, `package_version`, `technology` (and `technology_version` for Python)
- [ ] `powercore_version` is filled in
- [ ] I set a recognizable `unique_id`
- [ ] I clicked **Run workflow** and checked the results

---

## 11. Where to Learn More

- [`.github/workflows/currency-build-v2.yaml`](../.github/workflows/currency-build-v2.yaml): the workflow itself
- [`gha-script/v2-script/`](../gha-script/v2-script/): the helper scripts the workflow calls
- [`v2-templates/README.md`](../v2-templates/README.md): how V2 build scripts are structured
- [`v2-templates/BUILD_SCRIPT_GUIDE.md`](../v2-templates/BUILD_SCRIPT_GUIDE.md): how to write a V2 build script
- [`v2-templates/template-tools/MIGRATION_GUIDE.md`](../v2-templates/template-tools/MIGRATION_GUIDE.md): migrating an old script to V2
- [`n/numba/`](../n/numba/): a real, migrated example (`numba.sh` and `build_info.json`)
