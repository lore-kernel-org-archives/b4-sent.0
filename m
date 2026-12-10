From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 09:11:34 +0000
Subject: [meta-initramfs][PATCH] dracut,kexec-tools-klibc: use https for
 SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-initramfs-v1-1-f44263afdf85@ericsson.com>
X-B4-Tracking: v=1; b=H4sIAMVsGmsC/1XMQQqDMBBA0avIrA1kshDSq4iUmI46BVPJjKUg3
 r1RVy7f4v8NhDKTwKPaINOXhT+pAOsK4hTSSIZfxeCsa9BZbybVRZ4zaTCcWHOYBzHRegwWHXr
 fQEmXTAP/zm3bXZa1f1PU49Xe6w72/Q9aFt2AiAAAAA==
X-Change-ID: 20261209-https_meta-initramfs-c091a0121996
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796893902; l=2116;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=wHYUOqP4PFl3zRB+IwNbpDHxWwJ6OrlPQzKMIfwwCS4=;
 b=1d1ShoUDsxlYdVpYsZ0aNIgt1D0z27i4sBJkQp3YDaJ6zguQowgzyd+QKHldVPkc7Vy8HcunE
 Cqd5TGlRL63C41og9bhcmqTfEnJ8XQZbwQDkbuNk78kfSLOFMlKMW9r
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Use https instead, with protocol=https
for git sources.

Recipes: dracut, kexec-tools-klibc

Each was verified with 'bitbake -c fetch' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-initramfs/recipes-devtools/dracut/dracut_113.bb         | 2 +-
 meta-initramfs/recipes-kernel/kexec/kexec-tools-klibc_git.bb | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/meta-initramfs/recipes-devtools/dracut/dracut_113.bb b/meta-initramfs/recipes-devtools/dracut/dracut_113.bb
index 8a957c8528..b53cccdda6 100644
--- a/meta-initramfs/recipes-devtools/dracut/dracut_113.bb
+++ b/meta-initramfs/recipes-devtools/dracut/dracut_113.bb
@@ -8,7 +8,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=b234ee4d69f5fce4486a80fdaf4a4263"
 PE = "1"
 
 SRCREV = "091b134733d685677745dd36b4acbe1a52a2c50c"
-SRC_URI = "git://github.com/dracut-ng/dracut-ng.git;protocol=http;branch=main;tag=${PV}"
+SRC_URI = "git://github.com/dracut-ng/dracut-ng.git;protocol=https;branch=main;tag=${PV}"
 
 DEPENDS += "kmod"
 DEPENDS:append:libc-musl = " fts"
diff --git a/meta-initramfs/recipes-kernel/kexec/kexec-tools-klibc_git.bb b/meta-initramfs/recipes-kernel/kexec/kexec-tools-klibc_git.bb
index a532b10c47..f6e8c12c1e 100644
--- a/meta-initramfs/recipes-kernel/kexec/kexec-tools-klibc_git.bb
+++ b/meta-initramfs/recipes-kernel/kexec/kexec-tools-klibc_git.bb
@@ -11,7 +11,7 @@ DEPENDS = "zlib xz"
 
 inherit klibc autotools siteinfo
 
-SRC_URI = "git://git.kernel.org/pub/scm/utils/kernel/kexec/kexec-tools.git;branch=master"
+SRC_URI = "git://git.kernel.org/pub/scm/utils/kernel/kexec/kexec-tools.git;protocol=https;branch=master"
 SRCREV = "15d78e5799eea7ec5ea9c5897ae95aaa0ce8970c"
 
 UPSTREAM_CHECK_GITTAGREGEX = "^v(?P<pver>\d+(\.\d+)+)$"

---
base-commit: ff09a5f0e1d490fdaee69370dff55f6c0e706175
change-id: 20261209-https_meta-initramfs-c091a0121996

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

