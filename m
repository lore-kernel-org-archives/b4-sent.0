From: Zijie Zhao <zzjas98@gmail.com>
Date: Wed, 16 Dec 2026 16:58:13 -0600
Subject: [PATCH] accel/habanalabs/gaudi: fix ECC indication register
 offsets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l3165-v1-1-dc6d3506ed93@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIQXI2sC/yXMwQ5EMBCA4VeROW8TU0zCq4hDW4NBkHZtJOLdl
 T1+h/8/IbAXDlAlJ3j+SZB1icBPAm4wS89K2mjQqSbUSGqye6/mDKlQLRpbknFZzgQx2Dx3cry
 zuvk77HZk930OcF03ps76im4AAAA=
X-Change-ID: 20261216-kbug-l3165-d1ab96ac34e6
To: Konstantin Sinyuk <ksinyuk@kernel.org>, 
 Koby Elbaz <elbaz.koby@gmail.com>
Cc: Oded Gabbay <ogabbay@kernel.org>, Ofir Bitton <obitton@habana.ai>, 
 Dan Carpenter <error27@gmail.com>, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797461892; l=1596;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=Ywg2UzmM/vYLRzzaGUC3bn3vW/uuNTMHKTcA50rkC+0=;
 b=Y6CPrYQwbH1puatz9k2zhyMNdjkF+a5iHVCJGTWd2zjyQCDYK813/xNaHAnHhxv49U/hCOjDI
 Q/zAcO88+MdBNKxcJHAzhM8kTwfroHHQVREN+xMIoofVpRbe4AjcfDo
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

gaudi_extract_ecc_info() adds i * 4 to an address that already includes
the previous offsets, so it reads the indication registers at 0x0, 0x4,
0xc and 0x18 instead of 0x0, 0x4, 0x8 and 0xc. As a result, ECC error
details are lost or attributed to the wrong memory wrapper.

Compute each register address from the unmodified base.

Found by a static analysis tool.

Fixes: fcc6a4e60678 ("habanalabs: Extract ECC information from FW")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Compile-tested only (x86_64 allmodconfig, W=1); not run on hardware.
---
 drivers/accel/habanalabs/gaudi/gaudi.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/drivers/accel/habanalabs/gaudi/gaudi.c b/drivers/accel/habanalabs/gaudi/gaudi.c
index 17c69e0a1dad..dbcb139e17aa 100644
--- a/drivers/accel/habanalabs/gaudi/gaudi.c
+++ b/drivers/accel/habanalabs/gaudi/gaudi.c
@@ -6747,8 +6747,7 @@ static int gaudi_extract_ecc_info(struct hl_device *hdev,
 
 	/* Iterate through memory wrappers, a single bit must be set */
 	for (i = 0 ; i < num_mem_regs ; i++) {
-		err_addr += i * 4;
-		err_word = RREG32(err_addr);
+		err_word = RREG32(err_addr + i * 4);
 		if (err_word) {
 			err_bit = __ffs(err_word);
 			*memory_wrapper_idx = err_bit + (32 * i);

---
base-commit: 770ad12e9ec033b4e586f89805bdbc5f934dfc3d
change-id: 20261216-kbug-l3165-d1ab96ac34e6

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

