From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 29 Dec 2026 12:58:32 -0600
Subject: [PATCH ath-current] wifi: ath10k: free pkt_addr when idr_alloc()
 fails in mgmt tx
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-kbug-l3403-v1-1-2260fdd2b61c@illinois.edu>
X-B4-Tracking: v=1; b=H4sIANcCNGsC/yWM0Q6CMAwAf4X02SajCEF/xfhQZoGqmabbjAnh3
 53weLncLRDFVCKcqwVMPhr1FQrUhwr8zGES1FthIEddTdTjY8gTPpuja/DkPLckTGPHUIK3yaj
 fbXYBTjP6bCYhwXWXMQ938em/g3X9AenS6vx7AAAA
X-Change-ID: 20261228-kbug-l3403-90ca52ea2f6a
To: Jeff Johnson <jjohnson@kernel.org>
Cc: linux-wireless@vger.kernel.org, ath10k@lists.infradead.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798570711; l=1474;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=liKoiU2s6XF/Hk/UhI9G2VvdGN4Ku7fLbGrmoh2d9rQ=;
 b=haxq6X79V6jz3EE3dWX+sR4ZHUXlgWtx7FENV6V8oXOwyWqT8t1o6XFHGXG1GLqv7nWszUvTy
 HCMF+YuqQbDDXmC9by1JQISS5jiDCxxger/Ru9+tUVC4YLCkBw3cRgX
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If idr_alloc() fails in ath10k_wmi_mgmt_tx_alloc_msdu_id(), the error
is returned but pkt_addr is neither stored nor freed, so it is leaked.
Free it on that path.

Found by a static analysis tool.

Fixes: dc405152bb64 ("ath10k: handle mgmt tx completion event")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/wireless/ath/ath10k/wmi-tlv.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/wireless/ath/ath10k/wmi-tlv.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/net/wireless/ath/ath10k/wmi-tlv.c b/drivers/net/wireless/ath/ath10k/wmi-tlv.c
index 01f2d1fa9d7d..72703ae4a574 100644
--- a/drivers/net/wireless/ath/ath10k/wmi-tlv.c
+++ b/drivers/net/wireless/ath/ath10k/wmi-tlv.c
@@ -3078,6 +3078,8 @@ ath10k_wmi_mgmt_tx_alloc_msdu_id(struct ath10k *ar, struct sk_buff *skb,
 	ret = idr_alloc(&wmi->mgmt_pending_tx, pkt_addr, 0,
 			wmi->mgmt_max_num_pending_tx, GFP_ATOMIC);
 	spin_unlock_bh(&ar->data_lock);
+	if (ret < 0)
+		kfree(pkt_addr);
 
 	ath10k_dbg(ar, ATH10K_DBG_WMI, "wmi mgmt tx alloc msdu_id ret %d\n", ret);
 	return ret;

---
base-commit: 08d0d57c8b4e3bb880f959d2ef94c67d4cce8a40
change-id: 20261228-kbug-l3403-90ca52ea2f6a

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

