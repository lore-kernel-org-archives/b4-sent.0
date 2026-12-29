From: Daniel Turull <daniel.turull@ericsson.com>
Date: Tue, 29 Dec 2026 13:34:09 +0000
Subject: [PATCH v3] spdx30: add upstream backport refs to patch files
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-spdx-upstream-v3-1-451bb41ac7b8@ericsson.com>
X-B4-Tracking: v=1; b=H4sIANC2M2sC/3XOTQ6CMBAF4KuQrq1hpvwUV97DuIBSpSZQ0oEGQ
 7i7LW4MicuXvPnerIy0M5rYJVmZ096QsUMI4pQw1dXDU3PThswwxQIQgNPYLnweaXK67jnousC
 qlGVaIgs3o9MPs+ze7f7NNDcvraaIxEZnaLLuvQ96iL1/tgee8lI0FeZ5IxDENbyqiOxwVrZnk
 ff4A6A8AsiBK8BMSoBMVvkB2LbtA6vSoRkAAQAA
X-Change-ID: 20261211-spdx-upstream-1ea629787072
To: JPEWhacker@gmail.com, openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798551249; l=12001;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=JvkDlsPo3cT0Zo4KSTc6A1Z1oqHKwhW4As5qvYl28Bo=;
 b=Bl42+Hqjs2lwNELI7fcMVBbCwTtjulXhI4gw5Q8DVttzcrj4czpqtg5xVdHADZpcvP/B4q4Yq
 0TXjKCS5NIYAJyhNLRsDQeChypVhArO+Rhj5F43eBK7POaBb7Nw2Vbc
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patches with "Upstream-Status: Backport [...]" get a vcs ExternalRef per
upstream URL on their software_File, so that SBOM consumers can trace
patches back to upstream. As with the vcs reference of git downloads,
the locator is only the repository or commit URL. A commit that follows
a URL is added to the comment. It is done in the build document and in the
static one, where the VEX data links the CVEs to the patch files.

Headers that spread the URLs over several lines are not handled.

No recipe in meta-selftest has a backported patch, so add the
spdx-backport-test recipe with patches for the different header forms.

Tested with oe-selftest -r spdx.SPDX30Check.test_patch_upstream_backport_refs.

AI-Generated: Uses Kiro (claude-sonnet-5.5)
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
Changes in v3:
- Add Sign-off-by on the test patches to have patchtest happy.
- Link to v2: https://patch.msgid.link/20261228-spdx-upstream-v2-1-c12488114895@ericsson.com

Changes in v2:
- Adapt to new bitbake boolean expressions.
- Use new location for get_upstream_status from qa instead of patch
- Tested again with selftest -r spdx
- Rebased on top of master-next
- Link to v1: https://patch.msgid.link/20261211-spdx-upstream-v1-0-73b9255b3213@ericsson.com
---
 .../spdx/files/0001-backport-cve.patch             | 10 +++++
 .../spdx/files/0002-backport-two-urls.patch        |  9 +++++
 .../spdx/files/0003-backport-bare.patch            |  9 +++++
 .../spdx/files/0004-backport-git.patch             |  9 +++++
 .../spdx/files/0005-backport-punctuation.patch     |  9 +++++
 .../spdx/files/0006-backport-gitweb.patch          |  9 +++++
 .../recipes-test/spdx/spdx-backport-test_1.0.bb    | 19 +++++++++
 meta/lib/oe/spdx30_tasks.py                        | 45 +++++++++++++++++-----
 meta/lib/oeqa/selftest/cases/spdx.py               | 39 +++++++++++++++++++
 9 files changed, 148 insertions(+), 10 deletions(-)

diff --git a/meta-selftest/recipes-test/spdx/files/0001-backport-cve.patch b/meta-selftest/recipes-test/spdx/files/0001-backport-cve.patch
new file mode 100644
index 0000000000..5a5aaae7a0
--- /dev/null
+++ b/meta-selftest/recipes-test/spdx/files/0001-backport-cve.patch
@@ -0,0 +1,10 @@
+Fix something
+
+CVE: CVE-2099-0001
+Upstream-Status: Backport [https://git.example.com/proj/commit/?id=1111]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+
+--- /dev/null
++++ b/file1
+@@ -0,0 +1 @@
++file1
diff --git a/meta-selftest/recipes-test/spdx/files/0002-backport-two-urls.patch b/meta-selftest/recipes-test/spdx/files/0002-backport-two-urls.patch
new file mode 100644
index 0000000000..6d3096bc53
--- /dev/null
+++ b/meta-selftest/recipes-test/spdx/files/0002-backport-two-urls.patch
@@ -0,0 +1,9 @@
+Fix something else
+
+Upstream-Status: Backport [https://example.com/c/aaaa, https://example.com/c/bbbb]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+
+--- /dev/null
++++ b/file2
+@@ -0,0 +1 @@
++file2
diff --git a/meta-selftest/recipes-test/spdx/files/0003-backport-bare.patch b/meta-selftest/recipes-test/spdx/files/0003-backport-bare.patch
new file mode 100644
index 0000000000..d7c7e6ba82
--- /dev/null
+++ b/meta-selftest/recipes-test/spdx/files/0003-backport-bare.patch
@@ -0,0 +1,9 @@
+Fix something without a reference
+
+Upstream-Status: Backport
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+
+--- /dev/null
++++ b/file3
+@@ -0,0 +1 @@
++file3
diff --git a/meta-selftest/recipes-test/spdx/files/0004-backport-git.patch b/meta-selftest/recipes-test/spdx/files/0004-backport-git.patch
new file mode 100644
index 0000000000..93b0bf4fff
--- /dev/null
+++ b/meta-selftest/recipes-test/spdx/files/0004-backport-git.patch
@@ -0,0 +1,9 @@
+Fix something from a git repository
+
+Upstream-Status: Backport [git://git.example.com/proj.git 0123456789abcdef0123456789abcdef01234567]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+
+--- /dev/null
++++ b/file4
+@@ -0,0 +1 @@
++file4
diff --git a/meta-selftest/recipes-test/spdx/files/0005-backport-punctuation.patch b/meta-selftest/recipes-test/spdx/files/0005-backport-punctuation.patch
new file mode 100644
index 0000000000..fe08dd2d0a
--- /dev/null
+++ b/meta-selftest/recipes-test/spdx/files/0005-backport-punctuation.patch
@@ -0,0 +1,9 @@
+Fix something with a noisy header
+
+Upstream-Status: Backport [https://example.com/c/cccc 20230101, https://example.com/c/dddd deadbeef, https://example.com/c/eeee 0123456789abcdef0123456789abcdef0123456, https://example.com/c/ffff 0123456789abcdef0123456789abcdef012345678), see https://example.com/c/cccc.]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+
+--- /dev/null
++++ b/file5
+@@ -0,0 +1 @@
++file5
diff --git a/meta-selftest/recipes-test/spdx/files/0006-backport-gitweb.patch b/meta-selftest/recipes-test/spdx/files/0006-backport-gitweb.patch
new file mode 100644
index 0000000000..2e225a20e9
--- /dev/null
+++ b/meta-selftest/recipes-test/spdx/files/0006-backport-gitweb.patch
@@ -0,0 +1,9 @@
+Fix something from a gitweb URL
+
+Upstream-Status: Backport [https://git.example.com/?p=proj.git;a=commit;h=0123abcd]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+
+--- /dev/null
++++ b/file6
+@@ -0,0 +1 @@
++file6
diff --git a/meta-selftest/recipes-test/spdx/spdx-backport-test_1.0.bb b/meta-selftest/recipes-test/spdx/spdx-backport-test_1.0.bb
new file mode 100644
index 0000000000..d976f45cf5
--- /dev/null
+++ b/meta-selftest/recipes-test/spdx/spdx-backport-test_1.0.bb
@@ -0,0 +1,19 @@
+SUMMARY = "Test recipe for the upstream references of backported patches in SPDX"
+LICENSE = "MIT"
+LIC_FILES_CHKSUM = "file://${COMMON_LICENSE_DIR}/MIT;md5=0835ade698e0bcf8506ecda2f7b4f302"
+
+INHIBIT_DEFAULT_DEPS = True
+
+SRC_URI = "file://0001-backport-cve.patch \
+           file://0002-backport-two-urls.patch \
+           file://0003-backport-bare.patch \
+           file://0004-backport-git.patch \
+           file://0005-backport-punctuation.patch \
+           file://0006-backport-gitweb.patch \
+           "
+
+S = "${UNPACKDIR}"
+
+inherit nopackages
+
+EXCLUDE_FROM_WORLD = True
diff --git a/meta/lib/oe/spdx30_tasks.py b/meta/lib/oe/spdx30_tasks.py
index a8ae117e23..9fcbf0dc64 100644
--- a/meta/lib/oe/spdx30_tasks.py
+++ b/meta/lib/oe/spdx30_tasks.py
@@ -463,6 +463,28 @@ def enrich_source_package(d, dl, fd, file_name, primary_purpose):
             )
 
 
+def add_patch_upstream_refs(spdx_file, patch_file):
+    """Add the upstream URLs of a backported patch as external references."""
+    status = oe.qa.get_upstream_status(patch_file)
+    if not status or status[0] != "Backport":
+        return
+
+    seen = {url for r in spdx_file.externalRef for url in r.locator}
+    # A URL, which does not end in punctuation, and the full commit hash that may follow it
+    for url, rev in re.findall(r"((?:https?|git)://[^\s\]<>)]*[^\s\]<>).,;:'\"])(?:\s+([0-9a-f]{40})\b)?", status[1]):
+        if url in seen:
+            continue
+
+        seen.add(url)
+        spdx_file.externalRef.append(
+            oe.spdx30.ExternalRef(
+                externalRefType=oe.spdx30.ExternalRefType.vcs,
+                locator=[url],
+                comment="Upstream-Status: Backport" + (", commit " + rev if rev else ""),
+            )
+        )
+
+
 def set_package_identity(d, dl, fd):
     """Set name, version and PURL of a download that names a package.
 
@@ -525,6 +547,8 @@ def add_download_files(d, objset):
                     fd.localpath,
                     purposes=[primary_purpose],
                 )
+                if primary_purpose == oe.spdx30.software_SoftwarePurpose.patch:
+                    add_patch_upstream_refs(file, fd.localpath)
                 inputs.add(file)
 
         else:
@@ -872,17 +896,18 @@ def create_recipe_spdx(d):
                 )
                 patches = []
                 for idx, filepath in enumerate(resources):
-                    patches.append(
-                        recipe_objset.new_file(
-                            recipe_objset.new_spdxid(
-                                "patch", str(idx), os.path.basename(filepath)
-                            ),
-                            os.path.basename(filepath),
-                            filepath,
-                            purposes=[oe.spdx30.software_SoftwarePurpose.patch],
-                            hashfile=os.path.isfile(filepath),
-                        )
+                    patch = recipe_objset.new_file(
+                        recipe_objset.new_spdxid(
+                            "patch", str(idx), os.path.basename(filepath)
+                        ),
+                        os.path.basename(filepath),
+                        filepath,
+                        purposes=[oe.spdx30.software_SoftwarePurpose.patch],
+                        hashfile=os.path.isfile(filepath),
                     )
+                    if os.path.isfile(filepath):
+                        add_patch_upstream_refs(patch, filepath)
+                    patches.append(patch)
 
                 if patches:
                     recipe_objset.new_scoped_relationship(
diff --git a/meta/lib/oeqa/selftest/cases/spdx.py b/meta/lib/oeqa/selftest/cases/spdx.py
index 3cb2ad74d3..2cb58120a1 100644
--- a/meta/lib/oeqa/selftest/cases/spdx.py
+++ b/meta/lib/oeqa/selftest/cases/spdx.py
@@ -397,6 +397,45 @@ class SPDX30Check(SPDX3CheckBase, OESelftestTestCase):
             f"in SPDX output (defensive handling verified)"
         )
 
+    def test_patch_upstream_backport_refs(self):
+        """Test that the upstream URLs of backported patches are external references."""
+        vcs = oe.spdx30.ExternalRefType.vcs
+        comment = "Upstream-Status: Backport"
+        url = "https://git.example.com/proj/commit/?id=1111"
+
+        def patch_refs(objset):
+            return {
+                f.name: [(r.externalRefType, r.locator[0], r.comment) for r in f.externalRef]
+                for f in objset.foreach_type(oe.spdx30.software_File)
+            }
+
+        refs = patch_refs(self.check_recipe_spdx(
+            "spdx-backport-test",
+            "{DEPLOY_DIR_SPDX}/{SSTATE_PKGARCH}/builds/build-spdx-backport-test.spdx.json",
+        ))
+        self.assertEqual(refs["0001-backport-cve.patch"], [(vcs, url, comment)])
+        self.assertCountEqual(refs["0002-backport-two-urls.patch"], [
+            (vcs, "https://example.com/c/aaaa", comment),
+            (vcs, "https://example.com/c/bbbb", comment),
+        ])
+        self.assertEqual(refs["0003-backport-bare.patch"], [])
+        self.assertEqual(refs["0004-backport-git.patch"], [
+            (vcs, "git://git.example.com/proj.git", f"{comment}, commit 0123456789abcdef0123456789abcdef01234567"),
+        ])
+        self.assertEqual(refs["0005-backport-punctuation.patch"], [
+            (vcs, f"https://example.com/c/{c}", comment) for c in ("cccc", "dddd", "eeee", "ffff")
+        ])
+        self.assertEqual(refs["0006-backport-gitweb.patch"], [
+            (vcs, "https://git.example.com/?p=proj.git;a=commit;h=0123abcd", comment),
+        ])
+
+        refs = patch_refs(self.check_recipe_spdx(
+            "spdx-backport-test",
+            "{DEPLOY_DIR_SPDX}/{SSTATE_PKGARCH}/static/static-spdx-backport-test.spdx.json",
+            task="create_recipe_spdx",
+        ))
+        self.assertEqual(refs["0001-backport-cve.patch"], [(vcs, url, comment)])
+
     def test_version_extraction_patterns(self):
         """Test that version extraction works for various package formats.
 

---
base-commit: ba883d316dbb6c31fdf9781b786b06aa959373eb
change-id: 20261211-spdx-upstream-1ea629787072

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

