From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 09:41:40 +0000
Subject: [meta-xfce][PATCH] rodent-icon-theme,xfce4-panel-profiles: use
 https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-xfce-v1-1-7dea572406aa@ericsson.com>
X-B4-Tracking: v=1; b=H4sIANNzGmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3YySkoLi+NzUkkTdirTkVN0kMwtzAyOLlBQTA1MloK6CotS0zAq
 widGxEH5xaVJWanIJyJhouMZYpdpaAHwtd0F+AAAA
X-Change-ID: 20261209-https_meta-xfce-b687028dd405
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796895704; l=2261;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=qpypTIIypMTIeDamPFGGGHhAw+JREOz1Xq8jwnRA0eY=;
 b=vWvolQK6T08c81wJf3xeC8R65CtIePOCm7eAbFo5W1ykjbrm5DhH4fJEzQN+3cXzXuvmdEGR8
 SZvgwj1RBH7D+YE8mQLHrEA2zTKz7qVuDiNx9ozfwl8CbYd995z2ZbB
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Use https instead, with protocol=https
for git sources.

Recipes: rodent-icon-theme, xfce4-panel-profiles

Each was verified with 'bitbake -c fetch' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../recipes-apps/xfce4-panel-profiles/xfce4-panel-profiles_1.1.1.bb     | 2 +-
 meta-xfce/recipes-art/rodent-icon-theme/rodent-icon-theme_5.0.bb        | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/meta-xfce/recipes-apps/xfce4-panel-profiles/xfce4-panel-profiles_1.1.1.bb b/meta-xfce/recipes-apps/xfce4-panel-profiles/xfce4-panel-profiles_1.1.1.bb
index 24c96ea788..0841789b35 100644
--- a/meta-xfce/recipes-apps/xfce4-panel-profiles/xfce4-panel-profiles_1.1.1.bb
+++ b/meta-xfce/recipes-apps/xfce4-panel-profiles/xfce4-panel-profiles_1.1.1.bb
@@ -10,7 +10,7 @@ REQUIRED_DISTRO_FEATURES = "x11 gobject-introspection-data"
 
 DEPENDS += "intltool-native"
 
-SRC_URI = "http://archive.xfce.org/src/apps/${BPN}/1.1/${BP}.tar.xz"
+SRC_URI = "https://archive.xfce.org/src/apps/${BPN}/1.1/${BP}.tar.xz"
 SRC_URI[sha256sum] = "0126373a03778bb4894afa151de28d36bfc563ddab96d3bd7c63962350d34ba2"
 
 do_configure() {
diff --git a/meta-xfce/recipes-art/rodent-icon-theme/rodent-icon-theme_5.0.bb b/meta-xfce/recipes-art/rodent-icon-theme/rodent-icon-theme_5.0.bb
index 9d8cf7a457..f69c57e740 100644
--- a/meta-xfce/recipes-art/rodent-icon-theme/rodent-icon-theme_5.0.bb
+++ b/meta-xfce/recipes-art/rodent-icon-theme/rodent-icon-theme_5.0.bb
@@ -4,7 +4,7 @@ LIC_FILES_CHKSUM = "file://COPYING;md5=8ca43cbc842c2336e835926c2166c28b"
 
 inherit allarch autotools gtk-icon-cache
 
-SRC_URI = "http://sourceforge.net/projects/xffm/files/${BPN}/${BPN}-${PV}.tar.gz"
+SRC_URI = "https://sourceforge.net/projects/xffm/files/${BPN}/${BPN}-${PV}.tar.gz"
 SRC_URI[sha256sum] = "6ed00d16faa1f55b3bb7b13862de1d7f5cfd978b93e42487ded21595d0dbe208"
 
 FILES:${PN} += "${datadir}/icons"

---
base-commit: ff09a5f0e1d490fdaee69370dff55f6c0e706175
change-id: 20261209-https_meta-xfce-b687028dd405

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

