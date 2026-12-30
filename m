From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Wed, 30 Dec 2026 16:35:16 +0800
Subject: [PATCH iwlwifi-next 2/2] wifi: iwlwifi: fw: avoid u32 overflow in
 the TXF dump size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iwlwifi-fw-dump-size-overflow-v1-2-d664d52b117e@gmail.com>
References: <20261230-iwlwifi-fw-dump-size-overflow-v1-0-d664d52b117e@gmail.com>
In-Reply-To: <20261230-iwlwifi-fw-dump-size-overflow-v1-0-d664d52b117e@gmail.com>
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798619714; l=1808;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=8iwaN9F9C2n3covEuHHSJ6ZFQPen0lJS7Ukdqtz+IRU=;
 b=jWSFKI5ZY4vp4lVypHrbSEWZtmfBehAkah+bO/KC7/Mto9etR9pPsHD2HLkuM1jrBvXdDj85E
 kDrWmS8CKZ4DzLuGYY+PDIAG89N/vWNKARtuAAlBFUVTEb18xJ1jTKm
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwl_dump_ini_txf_get_size() adds the TX FIFO sizes from the firmware
to the region size in u32. Sizes that add up to 4 GiB or more wrap the
sum. The dump buffer is then too small, and iwl_dump_ini_txf_iter()
writes past its end. A sum that wraps to exactly 0 also restarts the
FIFO iteration, so the loop never ends.

Check each addition with check_add_overflow() and skip the region on
overflow, as for the RXF region.

Noticed during an LLM-assisted review. Reproduced in a userspace
harness under AddressSanitizer. Not tested on hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/intel/iwlwifi/fw/dbg.c | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)

diff --git a/drivers/net/wireless/intel/iwlwifi/fw/dbg.c b/drivers/net/wireless/intel/iwlwifi/fw/dbg.c
index 3f5143e5510d..1b6e63bce548 100644
--- a/drivers/net/wireless/intel/iwlwifi/fw/dbg.c
+++ b/drivers/net/wireless/intel/iwlwifi/fw/dbg.c
@@ -1188,15 +1188,21 @@ static u32 iwl_dump_ini_txf_get_size(struct iwl_fw_runtime *fwrt,
 		       sizeof(struct iwl_fw_ini_error_dump_register);
 
 	while (iwl_ini_txf_iter(fwrt, reg_data, size)) {
-		size += fifo_hdr;
-		if (!reg->fifos.hdr_only)
-			size += iter->fifo_size;
+		if (check_add_overflow(size, fifo_hdr, &size))
+			return 0;
+		if (!reg->fifos.hdr_only &&
+		    check_add_overflow(size, iter->fifo_size, &size))
+			return 0;
 	}
 
 	if (!size)
 		return 0;
 
-	return size + sizeof(struct iwl_fw_ini_error_dump);
+	if (check_add_overflow(size, (u32)sizeof(struct iwl_fw_ini_error_dump),
+			       &size))
+		return 0;
+
+	return size;
 }
 
 static u32 iwl_dump_ini_rxf_get_size(struct iwl_fw_runtime *fwrt,

-- 
2.34.1

