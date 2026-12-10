From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 09:35:05 +0000
Subject: [meta-networking][PATCH 2/2] openconnect: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-https_meta-networking-v1-2-6c4dfb7129b9@ericsson.com>
References: <20261210-https_meta-networking-v1-0-6c4dfb7129b9@ericsson.com>
In-Reply-To: <20261210-https_meta-networking-v1-0-6c4dfb7129b9@ericsson.com>
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796895313; l=1171;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=IwvaUXvPOdLnBCZ3vBmRxdjgSOjUlj9hGHl/bVVnKJ0=;
 b=ghZtZqxXYFYn7K0TBKnqkjlcbPyiU72bCyQ7Tqx/xQf+ABvvk3kFD2vfHtqX/AeR4P2XC/x5A
 eNwOQAaO96iAnP92t/ps2tI4itqhp/QJjY0Onkp8aviKX0jKXFNtO1F
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fetch over https instead of the unauthenticated git:// protocol.

git.infradead.org does not serve smart https; use the upstream gitlab
repository, same SRCREV.

Verified with 'bitbake -c fetch openconnect' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-networking/recipes-connectivity/openconnect/openconnect_9.21.bb | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/meta-networking/recipes-connectivity/openconnect/openconnect_9.21.bb b/meta-networking/recipes-connectivity/openconnect/openconnect_9.21.bb
index 2f7668c6e4..3128c05139 100644
--- a/meta-networking/recipes-connectivity/openconnect/openconnect_9.21.bb
+++ b/meta-networking/recipes-connectivity/openconnect/openconnect_9.21.bb
@@ -3,7 +3,7 @@ LICENSE = "LGPL-2.1-only"
 LIC_FILES_CHKSUM = "file://COPYING.LGPL;md5=4fbd65380cdd255951079008b364516c"
 
 SRC_URI = " \
-    git://git.infradead.org/users/dwmw2/openconnect.git;branch=master \
+    git://gitlab.com/openconnect/openconnect.git;protocol=https;branch=master \
 "
 SRCREV = "8b702bf2dbaf11302ed98629214b1df5d50a12aa"
 

-- 
2.51.0

