From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 09:07:07 +0000
Subject: [meta-gnome][PATCH] colord-gtk,libxklavier: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-gnome-v1-1-3708d0eca9ea@ericsson.com>
X-B4-Tracking: v=1; b=H4sIALprGmsC/0XMzQ5FMBBA4VeRWWui9Xd5FRGhBnMTJZ0SiXh35
 S7u8luccwKjJWQogxMs7sS0GA8ZBqCn1owoqPcGFalMqqgQk3MrNzO6VoxmmVFInSdJnKXdp+j
 BZ6vFgY53WdU/89Z9UbvnU/3LGq7rBkEPTB+AAAAA
X-Change-ID: 20261209-https_meta-gnome-1c744365b89d
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796893628; l=2228;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=5gLYtM3NlBqtP+7kN4gfPkpzEa1PCqzGYbwl1T7euyc=;
 b=tfqFRdwDhG3TW4/UFhuG1PqDB0ITGqbaKX0EO7NaHRlcaAcKO5V16fvhGDDPPOWkq9gGZzmFA
 x/J33luA8zgBLe1oD2m9ufJETEvKiYq1ruqeQkB/NAabSyaXQA0ACZR
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Use https instead, with protocol=https
for git sources.

Recipes: colord-gtk, libxklavier

Each was verified with 'bitbake -c fetch' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-gnome/recipes-gnome/libxklavier/libxklavier_5.4.bb   | 2 +-
 meta-gnome/recipes-support/colord-gtk/colord-gtk_0.3.1.bb | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/meta-gnome/recipes-gnome/libxklavier/libxklavier_5.4.bb b/meta-gnome/recipes-gnome/libxklavier/libxklavier_5.4.bb
index d3ca8c4f1b..69554449d8 100644
--- a/meta-gnome/recipes-gnome/libxklavier/libxklavier_5.4.bb
+++ b/meta-gnome/recipes-gnome/libxklavier/libxklavier_5.4.bb
@@ -11,7 +11,7 @@ REQUIRED_DISTRO_FEATURES = "x11"
 RDEPENDS:${PN} += "iso-codes xkbcomp"
 
 SRC_URI = " \
-    http://pkgs.fedoraproject.org/repo/pkgs/${BPN}/${BPN}-${PV}.tar.bz2/13af74dcb6011ecedf1e3ed122bd31fa/${BPN}-${PV}.tar.bz2 \
+    https://pkgs.fedoraproject.org/repo/pkgs/${BPN}/${BPN}-${PV}.tar.bz2/13af74dcb6011ecedf1e3ed122bd31fa/${BPN}-${PV}.tar.bz2 \
     file://fix-do_installe-failure.patch \
     file://0001-xklavier_config_xkb.c-Fix-keyboard-layout-settings-f.patch \
     file://0001-Drop-nonexistent-symbol-from-the-export-list.patch \
diff --git a/meta-gnome/recipes-support/colord-gtk/colord-gtk_0.3.1.bb b/meta-gnome/recipes-support/colord-gtk/colord-gtk_0.3.1.bb
index 1c6d34e461..f4935940f8 100644
--- a/meta-gnome/recipes-support/colord-gtk/colord-gtk_0.3.1.bb
+++ b/meta-gnome/recipes-support/colord-gtk/colord-gtk_0.3.1.bb
@@ -9,7 +9,7 @@ DEPENDS = " \
     colord \
 "
 
-SRC_URI = "http://www.freedesktop.org/software/colord/releases/${BPN}-${PV}.tar.xz"
+SRC_URI = "https://www.freedesktop.org/software/colord/releases/${BPN}-${PV}.tar.xz"
 SRC_URI[sha256sum] = "c176b889b75630a17f4e3d7ef24c09a3e12368e633496087459c8b53ac3a122d"
 
 PACKAGECONFIG ??= "gtk3 gtk4"

---
base-commit: ff09a5f0e1d490fdaee69370dff55f6c0e706175
change-id: 20261209-https_meta-gnome-1c744365b89d

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

