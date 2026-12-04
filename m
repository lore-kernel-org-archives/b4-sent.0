From: Daniel Turull <daniel.turull@ericsson.com>
Date: Fri, 04 Dec 2026 15:55:17 +0000
Subject: [auh][PATCH] b4-config: Add basic b4 config file
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-b4config-v1-1-82d0bd19e36d@ericsson.com>
X-B4-Tracking: v=1; b=H4sIAGTiEmsC/yXMQQ5AMBCF4avIrDVpqxVxFbGoMRiLkhaRiLsrl
 l/yv3dBpMAUoc4uCHRw5MUnqDwDnJwfSXCfDFrqUmlpRGdw8QOPQktbUYHWqR4h5Wuggc/vqml
 /x72bCbd337h9auG+H+PLGX5xAAAA
X-Change-ID: 20261204-b4config-2058e3c5a1dc
To: yocto-patches@lists.yoctoproject.org
Cc: alex.kanavin@gmail.com, Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796399726; l=994;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=9b0juF27+EgwVvicHOAL/nn+Rl7iFPjPjDS6URTfwSs=;
 b=RhrDolPdH0K0dEsF5GPUVMhz8fXdNdv984H/KEtZTq4bDG8ezt+gsswRENBJ/XbP+K8EQxFJs
 f2hQcYC/ypHC+qpPiStZghGSAXTpaJIdlhvgI7zbHxNs6x+6kMKkDnH
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

b4[1] is a very nice tool for mail-based contribution. A config[2] file
exists to set up a few defaults. We can use it to set the Cc recipients
to always add, in our case the mailing list.

Default configuration taken from oe-core and adapted to AUH.

[1] https://pypi.org/project/b4/
[2] https://b4.docs.kernel.org/en/latest/config.html

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .b4-config | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/.b4-config b/.b4-config
new file mode 100644
index 0000000..fc26dcf
--- /dev/null
+++ b/.b4-config
@@ -0,0 +1,5 @@
+[b4]
+  send-series-to = yocto-patches@lists.yoctoproject.org
+  send-series-cc = alex.kanavin@gmail.com
+  prep-pre-flight-checks = disable-needs-auto-to-cc, disable-needs-checking
+  send-presubject = "[auh]"

---
base-commit: 190d56344e6f633714c83802ef7b0b22c660c161
change-id: 20261204-b4config-2058e3c5a1dc

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

