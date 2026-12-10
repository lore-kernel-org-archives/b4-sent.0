From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 07:49:04 +0000
Subject: [meta-oe][PATCH 3/3] asyncmqtt: drop duplicate protocol from
 SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-srcuri_changes-v1-3-3cb1fb2c740d@ericsson.com>
References: <20261210-srcuri_changes-v1-0-3cb1fb2c740d@ericsson.com>
In-Reply-To: <20261210-srcuri_changes-v1-0-3cb1fb2c740d@ericsson.com>
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796888950; l=1037;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=QgouwdFKBDXKhqyEMSYu4y7TV1ieC5sYSfhIYAUx7lI=;
 b=Ig9dA9mOjGLBzcXiSWRu7fU04/lsy18TRd9NM6sE/O6yUdALYChkVnzFCHWx9zm3BgR+ubg1U
 QKkaGLg2Dt+BtFw8H2nFxeOOIiVkhbmBfmFMpsYkP22atRmD/tFoxHw
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The URL had protocol=http followed by protocol=https. The last one
wins, so remove the stale protocol=http.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-oe/recipes-connectivity/asyncmqtt/asyncmqtt_10.3.1.bb | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/meta-oe/recipes-connectivity/asyncmqtt/asyncmqtt_10.3.1.bb b/meta-oe/recipes-connectivity/asyncmqtt/asyncmqtt_10.3.1.bb
index ffa559e39e..47edab8aed 100644
--- a/meta-oe/recipes-connectivity/asyncmqtt/asyncmqtt_10.3.1.bb
+++ b/meta-oe/recipes-connectivity/asyncmqtt/asyncmqtt_10.3.1.bb
@@ -6,7 +6,7 @@ LIC_FILES_CHKSUM = "file://LICENSE;md5=e4224ccaecb14d942c71d31bef20d78c"
 
 CVE_PRODUCT = "async_mqtt"
 
-SRC_URI = "git://github.com/redboltz/async_mqtt;protocol=http;branch=main;protocol=https;tag=${PV}"
+SRC_URI = "git://github.com/redboltz/async_mqtt;protocol=https;branch=main;tag=${PV}"
 SRCREV = "0adc511b85358397d8ebb27c10f1ab62da3e3e05"
 
 DEPENDS = "openssl boost"

-- 
2.43.0

