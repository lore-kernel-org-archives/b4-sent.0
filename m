From: Egor Demkin <proshkapro25@gmail.com>
Date: Sun, 27 Dec 2026 18:14:10 +0300
Subject: [PATCH net-next] bnxt_en: Hoist synchronize_net() out of Tx ring
 loops in bnxt_tx_queue_stop/start()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-perf-bnxt-hoist-synchronize-net-v1-1-e432500e5f73@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNSw7CMAwFr1J5jaXUhfK5SsWiDS4xC6eKAypUv
 TspLEfvaWYB4yRscKkWSPwSk6gF6l0FPvR6Z5RbYSBHbU10xInTiIPOGUMUy2hv9SFFlQ+jcsb
 mRIc9uf7cNg6KZUo8yvwrdLAdlOcM1/9iz+HBPm8BWNcv8hccFY0AAAA=
X-Change-ID: 20261227-perf-bnxt-hoist-synchronize-net-3825420a9630
To: Michael Chan <michael.chan@broadcom.com>, 
 Pavan Chebbi <pavan.chebbi@broadcom.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Egor Demkin <proshkapro25@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798384451; l=4076;
 i=proshkapro25@gmail.com; s=default; h=from:subject:message-id;
 bh=rwt9xrTYO8RYoZtVzDaTXxqcNgAprLLv/BPNldQKiZo=;
 b=878Qh5hNmuExXMRka2G2uXGytHxfkZeK81W+Cz5QXOuE4wv4NWqdVvkz5jy7wLOUXrulUBMMd
 7gbOWSVLaNsBzZSIppy87e4Dz5EUHCRd27s1ZaVMx54wpBF4L9coIkG
X-Developer-Key: i=proshkapro25@gmail.com; a=ed25519;
 pk=lPvmeHvlHeXJlyelj/bUyf9EGXhEGGv1OIf1eEnVyME=
X-Endpoint-Received: by B4 Relay for proshkapro25@gmail.com/default with auth_id=2012
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Both bnxt_tx_queue_stop() and bnxt_tx_queue_start() iterate over all Tx
rings associated with a NAPI via `bnxt_for_each_napi_tx()` and call
synchronize_net() on every iteration after updating `txr->dev_state`.

When multiple Tx rings share a NAPI (e.g. multiple traffic classes /
CoS queues), this triggers up to BNXT_MAX_TXR_PER_NAPI sequential RCU
grace periods per stop and per start instead of one.

Follow the same pattern already used in bnxt_tx_disable() and
bnxt_tx_enable(): update `txr->dev_state` for all Tx rings on the NAPI
first, wait for a single synchronize_net() grace period when at least
one Tx ring is present, and then stop/free or start the queues.

Fixes: fe96d717d38e ("bnxt_en: Extend queue stop/start for TX rings")
Signed-off-by: Egor Demkin <proshkapro25@gmail.com>
---
Testing & Tooling Disclosure (Documentation/process/generated-content.rst):
- Detected via a Python static scan for synchronize_net() calls inside
  loops, followed by AI-assisted code review and patch drafting
  (Gemini), against commit a79543c10b20.
- Compile-tested on x86_64 with `make W=1 drivers/net/ethernet/broadcom/bnxt/bnxt.o`
  (0 new warnings) and checked with `scripts/checkpatch.pl --strict` (0 issues).
- Not runtime-tested on bnxt hardware.
---
 drivers/net/ethernet/broadcom/bnxt/bnxt.c | 53 ++++++++++++++++++-------------
 1 file changed, 31 insertions(+), 22 deletions(-)

diff --git a/drivers/net/ethernet/broadcom/bnxt/bnxt.c b/drivers/net/ethernet/broadcom/bnxt/bnxt.c
index eea7a0f89..26f589b10 100644
--- a/drivers/net/ethernet/broadcom/bnxt/bnxt.c
+++ b/drivers/net/ethernet/broadcom/bnxt/bnxt.c
@@ -11986,10 +11986,14 @@ static void bnxt_tx_queue_stop(struct bnxt *bp, int idx)
 	int i;
 
 	bnapi = bp->bnapi[idx];
-	bnxt_for_each_napi_tx(i, bnapi, txr) {
+	bnxt_for_each_napi_tx(i, bnapi, txr)
 		WRITE_ONCE(txr->dev_state, BNXT_DEV_STATE_CLOSING);
+
+	/* Make sure napi polls see @dev_state change */
+	if (bnapi->tx_ring[0])
 		synchronize_net();
 
+	bnxt_for_each_napi_tx(i, bnapi, txr) {
 		if (!(bnapi->flags & BNXT_NAPI_FLAG_XDP)) {
 			txq = netdev_get_tx_queue(bp->dev, txr->txq_index);
 			if (txq) {
@@ -12017,35 +12021,40 @@ static int bnxt_tx_queue_start(struct bnxt *bp, int idx)
 	/* All rings have been reserved and previously allocated.
 	 * Reallocating with the same parameters should never fail.
 	 */
-	bnxt_for_each_napi_tx(i, bnapi, txr) {
-		if (!bp->tph_mode)
-			goto start_tx;
+	if (bp->tph_mode) {
+		bnxt_for_each_napi_tx(i, bnapi, txr) {
+			rc = bnxt_hwrm_cp_ring_alloc_p5(bp, txr->tx_cpr);
+			if (rc)
+				return rc;
 
-		rc = bnxt_hwrm_cp_ring_alloc_p5(bp, txr->tx_cpr);
-		if (rc)
-			return rc;
+			rc = bnxt_hwrm_set_tx_ring_coal(bp, txr);
+			if (rc)
+				netdev_warn(bp->dev, "HWRM set coalescing failure rc: %d\n",
+					    rc);
 
-		rc = bnxt_hwrm_set_tx_ring_coal(bp, txr);
-		if (rc)
-			netdev_warn(bp->dev, "HWRM set coalescing failure rc: %d\n",
-				    rc);
+			rc = bnxt_hwrm_tx_ring_alloc(bp, txr, false);
+			if (rc)
+				return rc;
 
-		rc = bnxt_hwrm_tx_ring_alloc(bp, txr, false);
-		if (rc)
-			return rc;
+			txr->tx_prod = 0;
+			txr->tx_cons = 0;
+			txr->tx_hw_cons = 0;
+			txr->kick_pending = 0;
+			txr->kick_txbd0 = NULL;
+		}
+	}
 
-		txr->tx_prod = 0;
-		txr->tx_cons = 0;
-		txr->tx_hw_cons = 0;
-		txr->kick_pending = 0;
-		txr->kick_txbd0 = NULL;
-start_tx:
+	bnxt_for_each_napi_tx(i, bnapi, txr)
 		WRITE_ONCE(txr->dev_state, 0);
+
+	/* Make sure napi polls see @dev_state change */
+	if (bnapi->tx_ring[0])
 		synchronize_net();
 
-		if (bnapi->flags & BNXT_NAPI_FLAG_XDP)
-			continue;
+	if (bnapi->flags & BNXT_NAPI_FLAG_XDP)
+		return 0;
 
+	bnxt_for_each_napi_tx(i, bnapi, txr) {
 		txq = netdev_get_tx_queue(bp->dev, txr->txq_index);
 		if (txq)
 			netif_tx_start_queue(txq);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-perf-bnxt-hoist-synchronize-net-3825420a9630

Best regards,
--  
Egor Demkin <proshkapro25@gmail.com>

