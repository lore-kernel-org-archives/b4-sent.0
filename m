From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 09:39:39 +0000
Subject: [meta-webserver][PATCH] nginx,spawn-fcgi: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-webserver-v1-1-dc5fed1c0c72@ericsson.com>
X-B4-Tracking: v=1; b=H4sIAFtzGmsC/1XMQQ6CMBBG4auQWdsEGinBqxBiOvgjYyKSTkUTw
 t2tsGL5Ft9bSBEESpdsoYBZVF5jiuKUUTf48Q4jt9Rkc+sKm9dmiHHS6xPRmw846RnBlHwuXe0
 8VxVTolNAL99t27R765sf6OL/1Rx1S+v6A4vEVB2IAAAA
X-Change-ID: 20261209-https_meta-webserver-5b45696ab77b
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796895584; l=2081;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=LxhRnlBKJGKTRbEFc3tMe8mg0vrIc3JvTPzXoxvKhYQ=;
 b=q+aoYuyKbaARbONAWarPi/OV8ftxz1wvHjdDloEoIJwcp2WzXThWB/vM/Tg/+R3VGJgNCpn3V
 hcyYR4nbwl6AwHfaHVginX20G4mJS7hOkcKm6UpIxI6ik6KBORZQLfR
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Neither the git:// protocol nor plain http protects the integrity or
confidentiality of a download. Use https instead, with protocol=https
for git sources.

Recipes: nginx, spawn-fcgi

Each was verified with 'bitbake -c fetch' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-webserver/recipes-httpd/nginx/nginx.inc                  | 2 +-
 meta-webserver/recipes-support/spawn-fcgi/spawn-fcgi_1.6.6.bb | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/meta-webserver/recipes-httpd/nginx/nginx.inc b/meta-webserver/recipes-httpd/nginx/nginx.inc
index 81919b9eb1..a64e92cccd 100644
--- a/meta-webserver/recipes-httpd/nginx/nginx.inc
+++ b/meta-webserver/recipes-httpd/nginx/nginx.inc
@@ -12,7 +12,7 @@ SECTION = "net"
 DEPENDS = "libpcre2 zlib"
 
 SRC_URI = " \
-    http://nginx.org/download/nginx-${PV}.tar.gz \
+    https://nginx.org/download/nginx-${PV}.tar.gz \
     file://nginx-cross.patch \
     file://0001-Allow-the-overriding-of-the-endianness-via-the-confi.patch \
     file://nginx.conf \
diff --git a/meta-webserver/recipes-support/spawn-fcgi/spawn-fcgi_1.6.6.bb b/meta-webserver/recipes-support/spawn-fcgi/spawn-fcgi_1.6.6.bb
index 5ad93ebc69..7831d5dce8 100644
--- a/meta-webserver/recipes-support/spawn-fcgi/spawn-fcgi_1.6.6.bb
+++ b/meta-webserver/recipes-support/spawn-fcgi/spawn-fcgi_1.6.6.bb
@@ -4,7 +4,7 @@ HOMEPAGE = "http://redmine.lighttpd.net/projects/spawn-fcgi"
 LICENSE = "BSD-3-Clause"
 LIC_FILES_CHKSUM = "file://COPYING;md5=e4dac5c6ab169aa212feb5028853a579"
 
-SRC_URI = "http://download.lighttpd.net/spawn-fcgi/releases-1.6.x/spawn-fcgi-${PV}.tar.gz"
+SRC_URI = "https://download.lighttpd.net/spawn-fcgi/releases-1.6.x/spawn-fcgi-${PV}.tar.gz"
 
 SRC_URI[sha256sum] = "4ffe2e9763cf71ca52c3d642a7bfe20d6be292ba0f2ec07a5900c3110d0e5a85"
 

---
base-commit: ff09a5f0e1d490fdaee69370dff55f6c0e706175
change-id: 20261209-https_meta-webserver-5b45696ab77b

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

