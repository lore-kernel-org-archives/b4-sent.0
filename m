From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Wed, 30 Dec 2026 16:35:15 +0800
Subject: [PATCH iwlwifi-next 1/2] wifi: iwlwifi: fw: avoid u32 overflow in
 the RXF dump size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-iwlwifi-fw-dump-size-overflow-v1-1-d664d52b117e@gmail.com>
References: <20261230-iwlwifi-fw-dump-size-overflow-v1-0-d664d52b117e@gmail.com>
In-Reply-To: <20261230-iwlwifi-fw-dump-size-overflow-v1-0-d664d52b117e@gmail.com>
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798619714; l=1312;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=FTS8tsWvnxuVdk36/u+Rs3333q/qd+tBds7N/dWLVe0=;
 b=HODflLUw/2YRalg7Z3YVDvrPr82y4AwkTdSvrCQXNmaI8NBM8YCgRkXXc2BJ99ys8r3sis4n1
 tv+cXJ8ytq/COUp4DzLuqDRkPF+0nQMFEH7aObBu17V/hndbhAPUTRb
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwl_dump_ini_rxf_get_size() adds the firmware's RX FIFO size to the
region size in u32. A FIFO size close to 4 GiB wraps the sum. The dump
buffer is then too small, and iwl_dump_ini_rxf_iter() writes past its
end.

Check the sum with check_add_overflow() and skip the region on overflow,
as commit 56fe437aef2d ("wifi: iwlwifi: fw: fix integer overflow in INI
dump size calc") did for three other handlers.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/intel/iwlwifi/fw/dbg.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/wireless/intel/iwlwifi/fw/dbg.c b/drivers/net/wireless/intel/iwlwifi/fw/dbg.c
index af27df41b66b..3f5143e5510d 100644
--- a/drivers/net/wireless/intel/iwlwifi/fw/dbg.c
+++ b/drivers/net/wireless/intel/iwlwifi/fw/dbg.c
@@ -1213,7 +1213,8 @@ static u32 iwl_dump_ini_rxf_get_size(struct iwl_fw_runtime *fwrt,
 		return size;
 
 	iwl_ini_get_rxf_data(fwrt, reg_data, &rx_data);
-	size += rx_data.size;
+	if (check_add_overflow(size, rx_data.size, &size))
+		return 0;
 
 	return size;
 }

-- 
2.34.1

