From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 15:23:56 +0000
Subject: [PATCH net v3] net/smc: deregister the MR when SG mapping fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-smc-mr-v3-1-4247938e81eb@gmail.com>
X-B4-Tracking: v=1; b=H4sIAItyGWsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3eLcZN3cIt0Ug7TklGSLNJMkM1MloOKCotS0zAqwQdFKeaklSrE
 QweLSpKzU5BKQEUq1tQAgZgJrbwAAAA==
X-Change-ID: 20261209-smc-mr-d0fcdc8f4b65
To: dust.li@linux.alibaba.com, mjambigi@linux.ibm.com, 
 sidraya@linux.ibm.com, alibuda@linux.alibaba.com
Cc: linux-s390@vger.kernel.org, tonylu@linux.alibaba.com, pabeni@redhat.com, 
 kuba@kernel.org, guwen@linux.alibaba.com, netdev@vger.kernel.org, 
 linux-rdma@vger.kernel.org, willemb@google.com, vulab@iscas.ac.cn, 
 edumazet@kernel.org, horms@kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796829836; l=3091;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=LyuQ/eQofKvnPTccYmHQ5xf2uA4gr3TYqVeTr42vJF0=;
 b=7wH9CiJI9Z0Lg7XZQ0PCkLbSli/trRomzw3kj41nl9LJu62F5FZPvUIfXKtYnAc5BTY3iM1+/
 13qMq5UHsjBAtCGgceUrgbnideBWwRBPBcwPhoASDn+v9z72H027y1x
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Wentao Liang <vulab@iscas.ac.cn>

When smc_ib_map_mr_sg() maps fewer entries than the SG table holds,
smc_ib_get_memory_region() returns -EINVAL with the memory region
still allocated and its pointer left in buf_slot->mr[link_idx].
The caller only undoes the DMA mapping and frees the SG table, and
because buf_desc->is_map_ib[] is set only after this function
succeeds, smcr_buf_unmap_link() later skips the buffer.  Both the
MR and the pd->usecnt reference taken by ib_alloc_mr() are lost.

The stale pointer is also harmful: a retry takes the "already done"
shortcut and treats a memory region that was never mapped as valid.

Have smc_ib_map_mr_sg() check for a full mapping itself and return 0
or -EINVAL, as smc_ib_buf_map_sg() does for the DMA mapping, and
deregister the memory region and clear the slot in
smc_ib_get_memory_region() when it fails.

Found by code inspection. It has not been seen triggered.

[Suyuan: let smc_ib_map_mr_sg() check for a full mapping, as Dust
suggested]

Fixes: 897e1c245773 ("net/smc: use separate memory regions for RMBs")
Cc: stable@vger.kernel.org
Signed-off-by: Wentao Liang <vulab@iscas.ac.cn>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v3:
- smc_ib_map_mr_sg() now checks for a full mapping and returns 0 or
  -EINVAL, and smc_ib_get_memory_region() deregisters the MR when it
  fails, as discussed with Dust on v2.
- Drop the Reviewed-by tags from v1, since the code changed.

v2: https://lore.kernel.org/netdev/20261207-smc-mr-v2-1-84586876eece@gmail.com/
v1: https://lore.kernel.org/netdev/20261104022812.1484233-1-vulab@iscas.ac.cn/

Compile tested on x86_64 (W=1 and sparse, no new warnings).
---
 net/smc/smc_ib.c | 19 +++++++++++++------
 1 file changed, 13 insertions(+), 6 deletions(-)

diff --git a/net/smc/smc_ib.c b/net/smc/smc_ib.c
index daaa8a72da90..dfea999a564c 100644
--- a/net/smc/smc_ib.c
+++ b/net/smc/smc_ib.c
@@ -714,29 +714,36 @@ static int smc_ib_map_mr_sg(struct smc_buf_desc *buf_slot, u8 link_idx)
 			      buf_slot->sgt[link_idx].orig_nents,
 			      &offset, PAGE_SIZE);
 
-	return sg_num;
+	/* SMC protocol depends on mapping the whole SG list */
+	if (sg_num != buf_slot->sgt[link_idx].orig_nents)
+		return -EINVAL;
+
+	return 0;
 }
 
 /* Allocate a memory region and map the dma mapped SG list of buf_slot */
 int smc_ib_get_memory_region(struct ib_pd *pd, int access_flags,
 			     struct smc_buf_desc *buf_slot, u8 link_idx)
 {
+	int rc;
+
 	if (buf_slot->mr[link_idx])
 		return 0; /* already done */
 
 	buf_slot->mr[link_idx] =
 		ib_alloc_mr(pd, IB_MR_TYPE_MEM_REG, 1 << buf_slot->order);
 	if (IS_ERR(buf_slot->mr[link_idx])) {
-		int rc;
-
 		rc = PTR_ERR(buf_slot->mr[link_idx]);
 		buf_slot->mr[link_idx] = NULL;
 		return rc;
 	}
 
-	if (smc_ib_map_mr_sg(buf_slot, link_idx) !=
-			     buf_slot->sgt[link_idx].orig_nents)
-		return -EINVAL;
+	rc = smc_ib_map_mr_sg(buf_slot, link_idx);
+	if (rc) {
+		smc_ib_put_memory_region(buf_slot->mr[link_idx]);
+		buf_slot->mr[link_idx] = NULL;
+		return rc;
+	}
 
 	return 0;
 }



