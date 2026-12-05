From: Felix Huang <akafelixab@gmail.com>
Date: Fri, 04 Dec 2026 19:07:22 -0500
Subject: [PATCH] platform/raspberrypi: Pass NULL as the unused vc-sm-cma
 result pointer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-raspberrypi-vc-sm-null-result-v1-1-a25cc4451bcd@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSw6CMBAA0KuQWTsJbaB+rmJcQBl0TK3NDCUaw
 t0tuHybt4CSMClcqgWEZlZ+xwJzqMA/ungn5KEYbG2dsXWD0mnqSeSbGGeP+sKYQ0AhzWHCtm1
 ObjieR+M8lCMJjfzZ/+vtb839k/y0pbCuP+RgveWBAAAA
X-Change-ID: 20261204-raspberrypi-vc-sm-null-result-55486d79f16c
To: Raspberry Pi Kernel Maintenance <kernel-list@raspberrypi.com>, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 Broadcom internal kernel review list <bcm-kernel-feedback-list@broadcom.com>
Cc: linux-kernel@vger.kernel.org, linux-rpi-kernel@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, kernel test robot <lkp@intel.com>, 
 Felix Huang <akafelixab@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796429242; l=1282;
 i=akafelixab@gmail.com; s=20261128; h=from:subject:message-id;
 bh=U05C8R5otJRhioO+sTHmUtF3Q+3PQTR5L4nh85a7zKY=;
 b=Fl1L6kcIuCavPa8nhbBykOa34wM/cwa5CJPLTMze0IHY8R+btSGCF+9x+37x6mZBCfOc8ndJ4
 iTtFMWwoUvMBa9b93Nbco44Bj0kBYqfkrtz5V4qnzH8LMz7h1/Jbwo9
X-Developer-Key: i=akafelixab@gmail.com; a=ed25519;
 pk=Axl3BM1UWa+m0/AWcEhRIdIk/WY9FnY4wZkyQn64uVY=
X-Endpoint-Received: by B4 Relay for akafelixab@gmail.com/20261128 with auth_id=1670
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VC_MEM_REQUEST_REPLY call does not provide a result buffer.
Pass NULL rather than an integer zero for the result pointer to
silence the sparse "Using plain integer as NULL pointer" warning.

Reported-by: kernel test robot <lkp@intel.com>
Closes: https://lore.kernel.org/r/20261202053807.uwQze16e-lkp@intel.com/

Signed-off-by: Felix Huang <akafelixab@gmail.com>
---
 drivers/platform/raspberrypi/vc-sm-cma/vc_sm_cma_vchi.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/platform/raspberrypi/vc-sm-cma/vc_sm_cma_vchi.c b/drivers/platform/raspberrypi/vc-sm-cma/vc_sm_cma_vchi.c
index 54d3187355..77a9b81de8 100644
--- a/drivers/platform/raspberrypi/vc-sm-cma/vc_sm_cma_vchi.c
+++ b/drivers/platform/raspberrypi/vc-sm-cma/vc_sm_cma_vchi.c
@@ -508,6 +508,6 @@ int vc_sm_vchi_client_vc_mem_req_reply(struct sm_instance *handle,
 {
 	return vc_sm_cma_vchi_send_msg(handle,
 				       VC_SM_MSG_TYPE_VC_MEM_REQUEST_REPLY,
-				       msg, sizeof(*msg), 0, 0, cur_trans_id,
+				       msg, sizeof(*msg), NULL, 0, cur_trans_id,
 				       0);
 }

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261204-raspberrypi-vc-sm-null-result-55486d79f16c

Best regards,
--  
Felix Huang <akafelixab@gmail.com>

