From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 07 Dec 2026 15:35:27 +0000
Subject: [PATCH net v2] net/smc: deregister the MR when SG mapping fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-smc-mr-v2-1-84586876eece@gmail.com>
X-B4-Tracking: v=1; b=H4sIAD7SFmsC/yWMwQqDMBAFf0XeuQFdSYT+injQuNUVTCWrIoj/b
 mqPMwxzQjkKK97Zici7qHxDAnpl8GMbBjbSJwbl5ArKK6OzN3M01nYl+d5Z1xZI8RL5I8czqhF
 4RfOXunUT+/W3wHXdoECRTm8AAAA=
X-Change-ID: 20261207-smc-mr-55b32cd656a1
To: dust.li@linux.alibaba.com, alibuda@linux.alibaba.com, 
 sidraya@linux.ibm.com, mjambigi@linux.ibm.com
Cc: pabeni@redhat.com, linux-s390@vger.kernel.org, tonylu@linux.alibaba.com, 
 kuba@kernel.org, vulab@iscas.ac.cn, willemb@google.com, horms@kernel.org, 
 edumazet@kernel.org, netdev@vger.kernel.org, guwen@linux.alibaba.com, 
 linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796657727; l=2138;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=x7TVtBoS7zuG47ZjcL3vxDh92s1Zwy7nnAqv1esVPZw=;
 b=ZVT+XJ6zXapBvmzpXTuWGF47uzM7Gwb1zVBC209d2J9UejO2iu1WgUE7mSL+c5dKT1KWKZ4bu
 YQ84/lJRWvEAa/q9L8ExTbTAn/6x4OUsBQ/nCXRBcAudjyBxvJOV1ZJ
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

Deregister the memory region and clear the slot before returning.

Found by code inspection. It has not been seen triggered.

Fixes: 897e1c245773 ("net/smc: use separate memory regions for RMBs")
Cc: stable@vger.kernel.org
Signed-off-by: Wentao Liang <vulab@iscas.ac.cn>
Reviewed-by: Dust Li <dust.li@linux.alibaba.com>
Reviewed-by: Mahanta Jambigi <mjambigi@linux.ibm.com>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
v2 is Wentao's patch from November, resent with the review comments
addressed, since no new version came:
- Add the "net" tree to the subject prefix (Mahanta).
- Drop the malformed Assisted-by line (Dust, Mahanta).
- Say how the issue was found (netdev bot).
- Add the Reviewed-by tags given on v1.

I found the same leak independently and checked the fix. Compile
tested on x86_64 (W=1, no new warnings).

v1: https://lore.kernel.org/netdev/20261104022812.1484233-1-vulab@iscas.ac.cn/
---
 net/smc/smc_ib.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/net/smc/smc_ib.c b/net/smc/smc_ib.c
index daaa8a72da90..fa21d269196e 100644
--- a/net/smc/smc_ib.c
+++ b/net/smc/smc_ib.c
@@ -735,8 +735,11 @@ int smc_ib_get_memory_region(struct ib_pd *pd, int access_flags,
 	}
 
 	if (smc_ib_map_mr_sg(buf_slot, link_idx) !=
-			     buf_slot->sgt[link_idx].orig_nents)
+			     buf_slot->sgt[link_idx].orig_nents) {
+		smc_ib_put_memory_region(buf_slot->mr[link_idx]);
+		buf_slot->mr[link_idx] = NULL;
 		return -EINVAL;
+	}
 
 	return 0;
 }



