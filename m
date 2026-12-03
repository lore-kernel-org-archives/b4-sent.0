From: Florian Leferenz <florian.leferenz@wabtec.com>
Date: Thu, 03 Dec 2026 09:32:39 +0100
Subject: [PATCH wic] oe/path: don't follow symlinks in copyhardlinktree()'s
 hardlink test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-copyhardlinktree-dangling-symlink-v1-1-17e089e290a3@wabtec.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNyw6CQAxFf4V0bRNmRDT+imEB0wr1MZAOKoTw7
 xZdnpP7WCCxCic4ZwsovyVJHw3cLoPQ1bFlFDIGn/vS+XyPV5kw9MPc1UoPifdRmZEsadBimp+
 bxJM7HEsico0vwLYGZSv+fi7wkQDVX6ZXc+Mwbg+wrl9C7QPOjgAAAA==
X-Change-ID: 20261203-fix-copyhardlinktree-dangling-symlink-81576ddd1b24
To: yocto-patches@lists.yoctoproject.org
Cc: twoerner@gmail.com, Florian Leferenz <florian.leferenz@wabtec.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796286762; l=3670;
 i=florian.leferenz@wabtec.com; s=20261203; h=from:subject:message-id;
 bh=TUTqd2afitAwV3XPgP9MsFd7y9Ko0nNWmPAoW0iPpKw=;
 b=RwH2iYjrXB4FpPDJDK6bNv3qYaRg6vKTs9qj3dwHwm+mOzB6KXby5fTRQxy5YJ4H7yl96Fyj8
 3DUvHPQXXLKD1BPWVxjqxzF0Jar4pOtblR+OOrPqk0ezpslbliOyxtR
X-Developer-Key: i=florian.leferenz@wabtec.com; a=ed25519;
 pk=nb8d0MJNXLzEKULxD89J2Vd0ntxV70/bRdfLv3XNg1U=
X-Endpoint-Received: by B4 Relay for florian.leferenz@wabtec.com/20261203 with auth_id=1731
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

copyhardlinktree() decides between hardlinking and a full tar copy by
hardlinking the first file os.walk() returns. os.link() follows symlinks
by default, so when that entry is a symlink whose target does not exist
on the build host (e.g. var/lock -> /run/lock in a target rootfs) the
test fails with ENOENT and the whole tree is copied with tar instead.
Which entry comes first depends on the directory order of the host
filesystem, so the same rootfs is hardlinked on one build host and fully
copied on another.

Link the entry itself instead of its target and add a regression test.

Signed-off-by: Florian Leferenz <florian.leferenz@wabtec.com>
---
wic: fix copyhardlinktree() hardlink test with dangling symlinks
---
 src/wic/oe/path.py         |  2 +-
 tests/unit/test_oe_path.py | 29 +++++++++++++++++++++++++++--
 2 files changed, 28 insertions(+), 3 deletions(-)

diff --git a/src/wic/oe/path.py b/src/wic/oe/path.py
index 95bb964..6d61a6c 100644
--- a/src/wic/oe/path.py
+++ b/src/wic/oe/path.py
@@ -112,7 +112,7 @@ def copyhardlinktree(src, dst):
 
     if testfile is not None:
         try:
-            os.link(testfile, os.path.join(dst, 'testfile'))
+            os.link(testfile, os.path.join(dst, 'testfile'), follow_symlinks=False)
             os.unlink(os.path.join(dst, 'testfile'))
             canhard = True
         except Exception as e:
diff --git a/tests/unit/test_oe_path.py b/tests/unit/test_oe_path.py
index 3abe1f0..181128b 100644
--- a/tests/unit/test_oe_path.py
+++ b/tests/unit/test_oe_path.py
@@ -1,8 +1,9 @@
 """
 Unit tests for wic/oe/path.py, covering wic's own path logic: join,
 is_path_parent, symlink, make_relative_symlink, canonicalize, which_wild,
-and realpath. Thin standard-library wrappers (relative -> os.path.relpath,
-find -> os.walk) are left to the standard library.
+realpath and copyhardlinktree. Thin standard-library wrappers
+(relative -> os.path.relpath, find -> os.walk) are left to the standard
+library.
 """
 import errno
 import os
@@ -23,6 +24,7 @@ from wic.oe.path import (
     canonicalize,
     which_wild,
     realpath,
+    copyhardlinktree,
 )
 
 
@@ -376,3 +378,26 @@ class TestRealpath:
 
         monkeypatch.setattr(os.path, "isdir", boom)
         assert realpath(str(sub), str(tmp_path), use_physdir=False) == str(sub)
+
+
+class TestCopyhardlinktree:
+    def test_hardlinks_files(self, tmp_path):
+        src = tmp_path / "src"
+        (src / "sub").mkdir(parents=True)
+        (src / "sub" / "file").write_text("data")
+        dst = tmp_path / "dst"
+        copyhardlinktree(str(src), str(dst))
+        assert os.path.samefile(src / "sub" / "file", dst / "sub" / "file")
+
+    def test_dangling_symlink_as_first_entry_still_hardlinks(self, tmp_path):
+        # The hardlink test uses the first file os.walk() returns. A rootfs
+        # symlink such as var/lock -> /run/lock dangles on the build host and
+        # must not make the test fail and force a full tar copy.
+        src = tmp_path / "src"
+        (src / "sub").mkdir(parents=True)
+        os.symlink("/nonexistent/target", str(src / "dangling"))
+        (src / "sub" / "file").write_text("data")
+        dst = tmp_path / "dst"
+        copyhardlinktree(str(src), str(dst))
+        assert os.path.samefile(src / "sub" / "file", dst / "sub" / "file")
+        assert os.readlink(dst / "dangling") == "/nonexistent/target"

---
base-commit: 610a61a25e5fad0b62abd19d60f0b0e210b1df34
change-id: 20261203-fix-copyhardlinktree-dangling-symlink-81576ddd1b24

Best regards,
-- 
Florian Leferenz <florian.leferenz@wabtec.com>

