From: Egor Demkin <proshkapro25@gmail.com>
Date: Sun, 27 Dec 2026 18:13:52 +0300
Subject: [PATCH iwl-next] ice: Hoist synchronize_rcu() out of XDP ring loop
 in ice_destroy_xdp_rings()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-perf-ice-hoist-synchronize-rcu-v1-1-33077c985af8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWN0QrCMAwAf2Xk2YCrWIu/Ij5sWWYj0o2km9Oxf
 7fq43Fwt4KxChucqxWUZzEZUoF6VwHFJt0YpSsMbu987dwJR9YehRjjIJbRXomiDknejEoTtp0
 /UPDNkUKAEhmVe1l+gwvI84GJlwzXv7GpvTPlbx+27QOAtZ5BjAAAAA==
X-Change-ID: 20261227-perf-ice-hoist-synchronize-rcu-bd63c86a5c88
To: Tony Nguyen <anthony.l.nguyen@intel.com>, 
 Przemek Kitszel <przemyslaw.kitszel@intel.com>, 
 Jacob Keller <jacob.e.keller@intel.com>, 
 Alexander Lobakin <aleksander.lobakin@intel.com>, 
 Maciej Fijalkowski <maciej.fijalkowski@intel.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>
Cc: intel-wired-lan@lists.osuosl.org, netdev@vger.kernel.org, 
 bpf@vger.kernel.org, Egor Demkin <proshkapro25@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798384433; l=2359;
 i=proshkapro25@gmail.com; s=default; h=from:subject:message-id;
 bh=Wu29Jl1YipknRyG+AY95NXRVamQ+Nk6LgmhwuS5/T8s=;
 b=elP8ea0dimDhr4olqbmbBB07LnpK0c2cPDU4w6+4SjlhieGWvvubdCNQOQ+y2sS6YRSB/xQdv
 uULihMCw/q9DqJ+itOnXpFwv0FaE8db7iL2qQXh7o/nzUEmFRBqzb3l
X-Developer-Key: i=proshkapro25@gmail.com; a=ed25519;
 pk=lPvmeHvlHeXJlyelj/bUyf9EGXhEGGv1OIf1eEnVyME=
X-Endpoint-Received: by B4 Relay for proshkapro25@gmail.com/default with auth_id=2012
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In ice_destroy_xdp_rings(), synchronize_rcu() is called inside the
`ice_for_each_xdp_txq(vsi, i)` loop for every XDP Tx ring whose
descriptors are allocated.

On systems with many CPUs/queues (e.g. 128+ queues on E810 servers),
this executes `vsi->num_xdp_txq` sequential RCU grace periods instead
of one, causing multi-second stalls during XDP detach or VSI teardown.

ICE_VSI_DOWN is already set prior to calling ice_destroy_xdp_rings(),
and both ice_xdp_xmit() and ice_xsk_wakeup() check ICE_VSI_DOWN before
accessing XDP rings. Waiting for a single RCU grace period before the
loop is therefore sufficient to ensure all in-progress RCU readers
across all XDP queues have completed before any ring is freed.

Fixes: f9124c68f05f ("ice: synchronize_rcu() when terminating rings")
Signed-off-by: Egor Demkin <proshkapro25@gmail.com>
---
Testing & Tooling Disclosure (Documentation/process/generated-content.rst):
- Detected via a Python static scan for synchronize_rcu() calls inside
  loops, followed by AI-assisted caller review and patch drafting
  (Gemini), against commit a79543c10b20.
- Compile-tested on x86_64 with `make W=1 drivers/net/ethernet/intel/ice/ice_main.o`
  (0 warnings) and checked with `scripts/checkpatch.pl --strict` (0 issues).
- Not runtime-tested on ice hardware.
---
 drivers/net/ethernet/intel/ice/ice_main.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/intel/ice/ice_main.c b/drivers/net/ethernet/intel/ice/ice_main.c
index 4124a18e9..b30eff2ae 100644
--- a/drivers/net/ethernet/intel/ice/ice_main.c
+++ b/drivers/net/ethernet/intel/ice/ice_main.c
@@ -2812,12 +2812,12 @@ int ice_destroy_xdp_rings(struct ice_vsi *vsi, enum ice_xdp_cfg cfg_type)
 	}
 	mutex_unlock(&pf->avail_q_mutex);
 
+	synchronize_rcu();
+
 	ice_for_each_xdp_txq(vsi, i)
 		if (vsi->xdp_rings[i]) {
-			if (vsi->xdp_rings[i]->desc) {
-				synchronize_rcu();
+			if (vsi->xdp_rings[i]->desc)
 				ice_free_tx_ring(vsi->xdp_rings[i]);
-			}
 			kfree_rcu(vsi->xdp_rings[i]->ring_stats, rcu);
 			vsi->xdp_rings[i]->ring_stats = NULL;
 			kfree_rcu(vsi->xdp_rings[i], rcu);

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-perf-ice-hoist-synchronize-rcu-bd63c86a5c88

Best regards,
--  
Egor Demkin <proshkapro25@gmail.com>

