# Build Spark 4.0.4 (PySpark image) and fix the HIGH/CRITICAL CVEs

> DRAFT. The patch applies cleanly to a fresh `v4.0.4` checkout (`git apply --check` passed).
> The full Maven build and the image build with the patch have not been run yet.
> Fill in the `<...>` placeholders. Items marked **(guess)** must be confirmed on the build host.

## Part 1. Build Spark 4.0.4 and the image

### Step 1. Clone Spark

```bash
git clone https://github.com/apache/spark.git
cd spark
```

### Step 2. Check out 4.0.4

```bash
git checkout v4.0.4
git describe --tags      # expect: v4.0.4
```

### Step 3. Build with Maven

```bash
./build/mvn -DskipTests clean package -Pkubernetes -Phive -Phive-thriftserver    # profiles: (guess)
```

This creates `assembly/target/scala-2.13/jars`, which `docker-image-tool.sh` copies into the image in Step 5.

### Step 4. Build the Spark distribution tarball

```bash
./dev/make-distribution.sh --name cvefix --tgz -Pkubernetes -Phive -Phive-thriftserver    # profiles: (guess)
ls -l dist/ spark-4.0.4-bin-cvefix.tgz
```

`make-distribution.sh` runs Maven again by itself. It creates the `dist/` directory and the `.tgz`.

### Step 5. Build the image

Run from the Spark source root:

```bash
./bin/docker-image-tool.sh -r apache -t 4.0.4 \
  -p ./dist/kubernetes/dockerfiles/spark/bindings/python/Dockerfile build
```

This builds `apache/spark:4.0.4` and `apache/spark-py:4.0.4`.

How this script behaves from the source root (read from `bin/docker-image-tool.sh` in v4.0.4):
- The jars come from `assembly/target/scala-2.13/jars`, not from `dist/jars`.
- The base image uses the Dockerfile in `resource-managers/kubernetes/docker/src/main/dockerfiles/spark/`. The Python Dockerfile comes from `dist/` through `-p`.

The script calls `docker`. On a podman host, `podman-docker` has to be installed.

## Part 2. HIGH and CRITICAL CVEs reported on the unpatched build

### CRITICAL

| CVE | Package | Version | Location | Fixed in |
|---|---|---|---|---|
| CVE-2022-46337 | `org.apache.derby:derby` | 10.16.1.1 | `/opt/spark/examples/jars/derby-10.16.1.1.jar` | 10.14.2.1, 10.15.2.1, 10.16.1.2 |
| (id not recorded) | `jackson-mapper-asl` | 1.9.13 | `/opt/spark/examples/jars/` | none (status `affected`) |

### HIGH

| # | CVE | Package | Version | Location | Fixed in |
|---|---|---|---|---|---|
| 1 | CVE-2025-52999 | `jackson-core` | 2.12.7 | `hadoop-client-runtime-3.4.3.jar` | 2.15.0 |
| 2 | CVE-2026-68494 | `jackson-core` | 2.12.7 | `hadoop-client-runtime-3.4.3.jar` | 2.18.8, 2.21.4 |
| 3 | CVE-2026-89425 | `jackson-core` | 2.12.7 | `hadoop-client-runtime-3.4.3.jar` | 2.21.7, 2.22.3, 2.18.11 |
| 4 | CVE-2026-54512 | `jackson-databind` | 2.12.7.1 | `hadoop-client-runtime-3.4.3.jar` | 2.18.8, 3.1.4, 2.21.4 |
| 5 | CVE-2026-54513 | `jackson-databind` | 2.12.7.1 | `hadoop-client-runtime-3.4.3.jar` | 2.18.8, 2.21.4, 3.1.4 |
| 6 | CVE-2026-91776 | `jackson-databind` | 2.12.7.1 | `hadoop-client-runtime-3.4.3.jar` | 2.18.11, 2.21.7, 2.22.3 |
| 7 | CVE-2026-91777 | `jackson-databind` | 2.12.7.1 | `hadoop-client-runtime-3.4.3.jar` | 2.21.7, 2.18.11, 2.22.3 |
| 8 | CVE-2026-102554 | `guava` | 33.4.8-jre | `hadoop-client-runtime-3.4.3.jar` | 33.7.2 |
| 9 | CVE-2026-77422 | `jline-builtins` | 3.9.0 | `hadoop-client-runtime-3.4.3.jar` | 3.30.15, 4.3.1 |
| 10 | CVE-2026-77423 | `jline-builtins` | 3.9.0 | `hadoop-client-runtime-3.4.3.jar` | 3.30.15, 4.3.1 |
| 11 | CVE-2026-56740 | `jline-remote-telnet` | 3.9.0 | `hadoop-client-runtime-3.4.3.jar` | 3.30.14, 4.0.16, 4.2.1 |
| 12 | CVE-2026-56741 | `jline-remote-telnet` | 3.9.0 | `hadoop-client-runtime-3.4.3.jar` | 3.30.14, 4.0.16, 4.2.1 |
| 13 | CVE-2026-2332 | `jetty-http` | 9.4.57 | `hadoop-client-runtime-3.4.3.jar` | 9.4.60 |
| 14 | CVE-2026-2332 | `jetty-http` | 11.0.26 | `spark-core_2.13-4.0.4.jar` | 11.0.29 |
| 15 | CVE-2026-10050 | `jetty-security` | 11.0.26 | `spark-core_2.13-4.0.4.jar` | 11.0.31 |
| 16-19 | CVE-2026-136270 | `libc6`, `libc-bin`, `libc-gconv-modules-extra`, `locales` | 2.43-2ubuntu2.4 | Ubuntu package | 2.43-2ubuntu2.8 |
| 20 | CVE-2025-47273 | `setuptools` | 70.3.0 | Python | 78.1.1 (false positive, see below) |

## Part 3. Patch that fixes the CVEs

The patch file is [`spark-4.0.4-cve-fixes.patch`](spark-4.0.4-cve-fixes.patch). It changes two files in the Spark source:

| File | Change | Fixes |
|---|---|---|
| `pom.xml` | `parquet.version` 1.15.2 to **1.18.2** | The Jackson inside `parquet-jackson` |
| `pom.xml` | `hadoop.version` 3.4.1 to **3.4.3** | Gives the jar name `hadoop-client-runtime-3.4.3.jar` used below |
| `pom.xml` | `jetty.version` 11.0.24 to **11.0.26** | Matches the Jetty version in the images built so far. It does not fix the two Jetty rows in Part 2, which need 11.0.29 and 11.0.31. |
| `resource-managers/kubernetes/docker/src/main/dockerfiles/spark/Dockerfile` | `COPY examples` and the `ln -s spark-examples.jar` line removed | Derby CRITICAL and `jackson-mapper-asl` (rows in `/opt/spark/examples`) |
| Same Dockerfile | Added `apt-get install -y --only-upgrade libc6 libc-bin libc-gconv-modules-extra locales` | CVE-2026-136270 (4 glibc rows) |

### Step 6. Apply the patch (on a clean `v4.0.4` checkout)

```bash
cd spark
git status --short                        # expect no output
git apply --check /path/to/spark-4.0.4-cve-fixes.patch
git apply /path/to/spark-4.0.4-cve-fixes.patch
git diff --stat                           # expect pom.xml and the Dockerfile
```

### Step 7. Rebuild the Hadoop shaded client (fixes the 13 Hadoop jar rows)

The Jackson, Guava and jline rows come from inside `hadoop-client-runtime-3.4.3.jar`. They cannot be fixed from the Spark `pom.xml`.
The jar has to be rebuilt from Hadoop source with newer versions:

```bash
cd ..
git clone --depth 1 --branch rel/release-3.4.3 https://github.com/apache/hadoop.git
cd hadoop
mvn -B -ntp clean install -DskipTests -Dmaven.javadoc.skip=true -Drat.skip=true \
  -Djackson2.version=2.18.11 -Djackson2.databind.version=2.18.11 \
  -Dguava.version=33.7.2-jre -Djline.version=3.30.15 \
  -pl hadoop-client-modules/hadoop-client-runtime          # module selection: (guess)
```

Confirm the jar holds the fixed versions (each line must print the expected version):

```bash
J=hadoop-client-modules/hadoop-client-runtime/target/hadoop-client-runtime-3.4.3.jar
ls -l $J
for p in com.fasterxml.jackson.core/jackson-core com.fasterxml.jackson.core/jackson-databind \
         com.google.guava/guava org.jline/jline org.jline/jline-builtins; do
  echo -n "$p "; unzip -p $J META-INF/maven/$p/pom.properties | sed -n 's/^version=//p'
done
# expect: 2.18.11, 2.18.11, 33.7.2-jre, 3.30.15, 3.30.15
```

The exact Maven command for this jar was not recorded. Only the four version options come from the build host. If the build or the check fails, add `-am` to the command and update this file.

### Step 8. Rebuild Spark (Steps 3 and 4 again, now with the patch)

```bash
cd ../spark
./build/mvn -DskipTests clean package -Pkubernetes -Phive -Phive-thriftserver
./dev/make-distribution.sh --name cvefix --tgz -Pkubernetes -Phive -Phive-thriftserver
ls assembly/target/scala-2.13/jars | grep -E "parquet-(column|hadoop|jackson)|hadoop-client-runtime|jetty-http"
```

Expect `parquet-*-1.18.2.jar`, `hadoop-client-runtime-3.4.3.jar` and `jetty-http-11.0.26.jar`.

### Step 9. Swap in the rebuilt Hadoop jar

Run this before the image build. Spark picks up the jar from `assembly/target/scala-2.13/jars` when you run `docker-image-tool.sh` from the source root:

```bash
HJ=../hadoop/hadoop-client-modules/hadoop-client-runtime/target/hadoop-client-runtime-3.4.3.jar
cp $HJ assembly/target/scala-2.13/jars/hadoop-client-runtime-3.4.3.jar
cp $HJ dist/jars/hadoop-client-runtime-3.4.3.jar
sha256sum $HJ assembly/target/scala-2.13/jars/hadoop-client-runtime-3.4.3.jar dist/jars/hadoop-client-runtime-3.4.3.jar
```

All three hashes must be identical. The `.tgz` from Step 8 still holds the original jar. Do not publish that tarball, or re-create it after the swap.

### Step 10. Rebuild the image (Step 5 again)

```bash
./bin/docker-image-tool.sh -r apache -t 4.0.4 \
  -p ./dist/kubernetes/dockerfiles/spark/bindings/python/Dockerfile build
```
