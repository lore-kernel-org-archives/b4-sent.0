From: Egor Demkin <proshkapro25@gmail.com>
Date: Sun, 27 Dec 2026 17:49:34 +0300
Subject: [PATCH iwl-next] i40e: Hoist synchronize_rcu() out of queue
 cleanup loop in i40e_down()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-perf-i40e-hoist-synchronize-rcu-v1-1-4ecc1f8ec2ff@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNQQrCMBAAv1L27EKaiqJfEQ9J3JgVScpuqtXSv
 xv1OAzMLKAkTArHbgGhByuX3KDfdBCSy1dCvjQGa+yut3aPI0lE3hrCVFgr6iuHJCXzm1DChOb
 gvaPBxTAYaJVRKPL8O5yAn3fMNFc4/41O/kahfgewrh/5+TuOjQAAAA==
X-Change-ID: 20261227-perf-i40e-hoist-synchronize-rcu-09bbae3afc30
To: Tony Nguyen <anthony.l.nguyen@intel.com>, 
 Przemek Kitszel <przemyslaw.kitszel@intel.com>, 
 Jacob Keller <jacob.e.keller@intel.com>, 
 Alexander Lobakin <aleksander.lobakin@intel.com>, 
 Maciej Fijalkowski <maciej.fijalkowski@intel.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: intel-wired-lan@lists.osuosl.org, netdev@vger.kernel.org, 
 Egor Demkin <proshkapro25@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798383006; l=2804;
 i=proshkapro25@gmail.com; s=default; h=from:subject:message-id;
 bh=HyzbFAxo5bHfVsti/nCPw0GD2YPBL/fuX9MtUpkaniQ=;
 b=quXrJhJWLGIVvfejjrBmxQ9wBQ84p68wDSC7hcc6Ss7Je5a+XXOvsuXMY1yMSMFJFALMdr20s
 wi7JU28xH66BXMyfyAsvHXNIGi1T4gbCzRleDZthOsjksmx9xXWZGLH
X-Developer-Key: i=proshkapro25@gmail.com; a=ed25519;
 pk=lPvmeHvlHeXJlyelj/bUyf9EGXhEGGv1OIf1eEnVyME=
X-Endpoint-Received: by B4 Relay for proshkapro25@gmail.com/default with auth_id=2012
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In i40e_down(), synchronize_rcu() is called inside the per-queue cleanup
loop `for (i = 0; i < vsi->num_queue_pairs; i++)` whenever XDP is
enabled on the VSI.

On systems with many queue pairs (e.g., 64+ queues on multi-core
servers), this executes vsi->num_queue_pairs sequential RCU grace
periods instead of one, causing multi-second stalls (often while
holding RTNL) during interface teardown, reset, or reconfiguration.

All callers of i40e_down() already set __I40E_VSI_DOWN or
__I40E_CONFIG_BUSY prior to calling i40e_down(), and both
i40e_xdp_xmit() and i40e_xsk_wakeup() check those flags before
accessing any XDP ring. Waiting for a single RCU grace period before the
loop is therefore sufficient to ensure all in-progress ndo_xdp_xmit()
and ndo_xsk_wakeup() calls across all queues have completed before any
XDP ring is cleaned.

Fixes: 59eb2a884f53 ("i40e: fix XDP_REDIRECT/XDP xmit ring cleanup race")
Signed-off-by: Egor Demkin <proshkapro25@gmail.com>
---
Testing & Tooling Disclosure (Documentation/process/generated-content.rst):
- Detected via a Python static scan for synchronize_rcu() calls inside
  loops, followed by AI-assisted caller review and patch drafting
  (Gemini), against commit a79543c10b20.
- Compile-tested on x86_64 with `make W=1 drivers/net/ethernet/intel/i40e/i40e_main.o`
  (0 warnings), checked with `scripts/checkpatch.pl --strict` (0 issues),
  and verified via `llvm-objdump -dr` that synchronize_rcu() is called
  once before the ring-cleanup loop.
- Not runtime-tested on i40e hardware.
---
 drivers/net/ethernet/intel/i40e/i40e_main.c | 13 +++++++------
 1 file changed, 7 insertions(+), 6 deletions(-)

diff --git a/drivers/net/ethernet/intel/i40e/i40e_main.c b/drivers/net/ethernet/intel/i40e/i40e_main.c
index c8337bef5..4adc99794 100644
--- a/drivers/net/ethernet/intel/i40e/i40e_main.c
+++ b/drivers/net/ethernet/intel/i40e/i40e_main.c
@@ -7611,15 +7611,16 @@ void i40e_down(struct i40e_vsi *vsi)
 		i40e_force_link_state(vsi->back, false);
 	i40e_napi_disable_all(vsi);
 
+	/* Make sure that in-progress ndo_xdp_xmit and
+	 * ndo_xsk_wakeup calls are completed.
+	 */
+	if (i40e_enabled_xdp_vsi(vsi))
+		synchronize_rcu();
+
 	for (i = 0; i < vsi->num_queue_pairs; i++) {
 		i40e_clean_tx_ring(vsi->tx_rings[i]);
-		if (i40e_enabled_xdp_vsi(vsi)) {
-			/* Make sure that in-progress ndo_xdp_xmit and
-			 * ndo_xsk_wakeup calls are completed.
-			 */
-			synchronize_rcu();
+		if (i40e_enabled_xdp_vsi(vsi))
 			i40e_clean_tx_ring(vsi->xdp_rings[i]);
-		}
 		i40e_clean_rx_ring(vsi->rx_rings[i]);
 	}
 

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-perf-i40e-hoist-synchronize-rcu-09bbae3afc30

Best regards,
--  
Egor Demkin <proshkapro25@gmail.com>

