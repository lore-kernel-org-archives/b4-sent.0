From: Dave Butler <david.butler@appgate.com>
Date: Wed, 09 Dec 2026 20:07:49 +0000
Subject: [PATCH iwl-net v2] iavf: cap max frame size and max MTU at the MAC
 maximum of 9728
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-iavf-v2-v2-1-40afc11572b9@appgate.com>
X-B4-Tracking: v=1; b=H4sIABS1GWsC/yWMwQqDMBAFf0Xe2YW4itD+SvGQxk27pcSS2LQg/
 rtRj8MMsyBJVEm4VguiZE06hQJcV3BPGx5COhYGG+4bNhdSmz1lJm8b77q266U1KPUnitf/cbp
 Bf28KMmM4RfreX+Lm/YN13QBht8OfdAAAAA==
X-Change-ID: 20261209-iavf-v2-fa1fc4346e30
To: intel-wired-lan@lists.osuosl.org
Cc: linux-kernel@vger.kernel.org, 
 Alexander Lobakin <aleksander.lobakin@intel.com>, netdev@vger.kernel.org, 
 Przemek Kitszel <przemyslaw.kitszel@intel.com>, Kohei Enju <kohei@enjuk.jp>, 
 Aleksandr Loktionov <aleksandr.loktionov@intel.com>, 
 Tony Nguyen <anthony.l.nguyen@intel.com>, 
 Dave Butler <david.butler@appgate.com>, 
 Jacob Keller <jacob.e.keller@intel.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796846868; l=7018;
 i=david.butler@appgate.com; s=agun-relay; h=from:subject:message-id;
 bh=dCSGu5d0I54c0XH0diAVtmCekuEkn7OFWx0UBLkuB70=;
 b=Mm56L8Es8JUXnXHH5CKVzgltJoI8irGIuXBhGiLhIjsQhcoQW3hq/6LM5HR0pYolYOnh4ANQ9
 UsIkux6sgZGDp/tTk9ON4+Q7IacIstj090A1VLR3zhsxx0iA7EPZpVj
X-Developer-Key: i=david.butler@appgate.com; a=ed25519;
 pk=LcLlsrKZhYth62YutgL9FMXiMdrU/1p28umDwN9qtdw=
X-Endpoint-Received: by B4 Relay for david.butler@appgate.com/agun-relay with auth_id=1814
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 5fa4caff59f2 ("iavf: switch to Page Pool"), when the PF
does not advertise a max frame size (vf_res->max_mtu == 0), the VF
derives both limits from the Page Pool multi-buffer ceiling, which is
16382 bytes with 4K pages:

	max_pkt_size    = LIBIE_MAX_RX_FRM_LEN() = 16382
	netdev->max_mtu = LIBIE_MAX_MTU          = 16356

Before that commit max_pkt_size was capped at IAVF_MAX_RXBUFFER (9728)
and max_mtu was fixed at 9702. Commit b84852170153 ("iavf: fix
netdev->max_mtu to respect actual hardware limit") made max_mtu follow
the frame size advertised by the PF, but a PF that advertises none
still gets 16356.

The MACs behind iavf (Intel E8xx/X7xx) support frames of at most 9728
bytes, and the Linux ice and i40e PFs never advertise more, so they do
not hit this. The ESXi "icen" PF for E810 does: guests behind it report
maxmtu 16356 and no "invalid max frame size" warning is printed, so icen
advertises max_mtu == 0 (or exactly 16382). The VF then sends
max_pkt_size = 16382 in VIRTCHNL_OP_CONFIG_VSI_QUEUES, icen rejects it,
and the queues never come up:

	iavf 0000:0b:00.0: PF returned error -5 (IAVF_ERR_PARAM) to our request 6
	iavf 0000:0b:00.0 ens192: NETDEV WATCHDOG: CPU: 3: transmit queue 3 timed out

virtchnl does not define what max_mtu == 0 means, and no PF that iavf
supports can carry frames above 9728, so treat it as "use the MAC
maximum", as the VF did before the Page Pool conversion.

Add IAVF_MAX_FRAME_SIZE (9728) and IAVF_MAX_MTU (9702). Cap
max_pkt_size at IAVF_MAX_FRAME_SIZE, and use IAVF_MAX_MTU as max_mtu
when the PF advertises no value or an invalid one, and as an upper
bound otherwise. iavf_configure_queues() still reads vf_res on every
call, so a smaller limit advertised after a reset (e.g. ice subtracts
VLAN_HLEN when a port VLAN is added) is still honoured. With icen this
restores the pre-Page Pool values, and an MTU above 9702 is now
rejected by dev_validate_mtu(). A PF value between 9729 and 16382 is
clamped silently; values above 16382 and too-small values still warn.

Found in production on E810 + ESXi icen with SR-IOV and reproduced on
E810-C (NVM 3.00) with ESXi 8.0.3 and icen 1.14.2.0. Tested there:
unpatched, the queues never come up; patched, the VF comes up at 25G
with maxmtu 9702, MTU 12000 is rejected and MTU 9000 is accepted. Also
tested against the Linux ice PF on the same E810, adding and removing a
port VLAN while the VF is up: no errors.

Fixes: 5fa4caff59f2 ("iavf: switch to Page Pool")
Cc: stable@vger.kernel.org # v6.10+
Link: https://community.intel.com/t5/Ethernet-Products/E810-C-iavf-driver-issue-on-Linux-6-12/m-p/1737490
Signed-off-by: Dave Butler <david.butler@appgate.com>
---
v2:
 - also cap netdev->max_mtu (at 9702) so it matches the capped
   max_pkt_size; raised by the Sashiko AI review bot on the net PR:
   https://lore.kernel.org/netdev/20260928230429.495442-1-anthony.l.nguyen@intel.com/T/#me6ef69bdc42c3c1642d050e6b069ffca10e817e9
 - add iavf-local IAVF_MAX_FRAME_SIZE / IAVF_MAX_MTU instead of reusing
   LIBIE_MAX_RX_BUF_LEN (a descriptor limit) for the MAC limit
 - warning text: "using default MTU" -> "using max MTU"
 - commit message: both limits, b84852170153, ice/i40e vs icen, port
   VLAN handling, how it was found and the hardware it was tested on
 - target iwl-net; add Cc: stable; Closes: -> Link: for the forum thread
 - dropped v1 Acked-by/Reviewed-by tags due to the new max_mtu change
 - v1 ("iavf: cap advertised max_pkt_size at the single-buffer HW
   limit") is already in the iwl-net dev-queue. This v2 is based on net
   and is a full replacement: please drop v1 and apply this instead. If
   you would rather keep v1 and take the max_mtu change as a follow-up on
   top of it, I can send that instead.
 - v1: https://lore.kernel.org/intel-wired-lan/20260616200152.1421033-1-david.butler@appgate.com/

Stable: the iavf_main.c hunk modifies code added by b84852170153 ("iavf:
fix netdev->max_mtu to respect actual hardware limit"), which is already
in 6.12.y and 6.18.y; this patch applies to those trees with line
offsets only.

The failure also reproduces with icen 2.3.3.0 and with E810 NVM 4.51.
---
 drivers/net/ethernet/intel/iavf/iavf_main.c     | 12 +++++++-----
 drivers/net/ethernet/intel/iavf/iavf_txrx.h     |  4 ++++
 drivers/net/ethernet/intel/iavf/iavf_virtchnl.c |  1 +
 3 files changed, 12 insertions(+), 5 deletions(-)

diff --git a/drivers/net/ethernet/intel/iavf/iavf_main.c b/drivers/net/ethernet/intel/iavf/iavf_main.c
index 4de3ea852..84c2a255e 100644
--- a/drivers/net/ethernet/intel/iavf/iavf_main.c
+++ b/drivers/net/ethernet/intel/iavf/iavf_main.c
@@ -2812,16 +2812,18 @@ static void iavf_init_config_adapter(struct iavf_adapter *adapter)
 	 * Convert to MTU.
 	 */
 	if (!adapter->vf_res->max_mtu) {
-		netdev->max_mtu = LIBIE_MAX_MTU;
+		netdev->max_mtu = IAVF_MAX_MTU;
 	} else if (adapter->vf_res->max_mtu < LIBETH_RX_LL_LEN + ETH_MIN_MTU ||
 		   adapter->vf_res->max_mtu >
 			   LIBETH_RX_LL_LEN + LIBIE_MAX_MTU) {
 		netdev_warn_once(adapter->netdev,
-				 "invalid max frame size %d from PF, using default MTU %d",
-				 adapter->vf_res->max_mtu, LIBIE_MAX_MTU);
-		netdev->max_mtu = LIBIE_MAX_MTU;
+				 "invalid max frame size %d from PF, using max MTU %d",
+				 adapter->vf_res->max_mtu, IAVF_MAX_MTU);
+		netdev->max_mtu = IAVF_MAX_MTU;
 	} else {
-		netdev->max_mtu = adapter->vf_res->max_mtu - LIBETH_RX_LL_LEN;
+		netdev->max_mtu = min_t(u32, IAVF_MAX_MTU,
+					adapter->vf_res->max_mtu -
+					LIBETH_RX_LL_LEN);
 	}
 
 	if (!is_valid_ether_addr(adapter->hw.mac.addr)) {
diff --git a/drivers/net/ethernet/intel/iavf/iavf_txrx.h b/drivers/net/ethernet/intel/iavf/iavf_txrx.h
index df49b0b1d..6e78619a1 100644
--- a/drivers/net/ethernet/intel/iavf/iavf_txrx.h
+++ b/drivers/net/ethernet/intel/iavf/iavf_txrx.h
@@ -105,6 +105,10 @@ enum iavf_dyn_idx_t {
 		prefetch((n));				\
 	} while (0)
 
+/* Max frame size supported by Intel E8xx/X7xx MACs */
+#define IAVF_MAX_FRAME_SIZE	9728U
+#define IAVF_MAX_MTU		(IAVF_MAX_FRAME_SIZE - LIBETH_RX_LL_LEN)
+
 #define IAVF_MAX_BUFFER_TXD	8
 #define IAVF_MIN_TX_LEN		17
 
diff --git a/drivers/net/ethernet/intel/iavf/iavf_virtchnl.c b/drivers/net/ethernet/intel/iavf/iavf_virtchnl.c
index e6b7e8f82..f640c6c8a 100644
--- a/drivers/net/ethernet/intel/iavf/iavf_virtchnl.c
+++ b/drivers/net/ethernet/intel/iavf/iavf_virtchnl.c
@@ -383,6 +383,7 @@ void iavf_configure_queues(struct iavf_adapter *adapter)
 
 	max_frame = LIBIE_MAX_RX_FRM_LEN(adapter->rx_rings->pp->p.offset);
 	max_frame = min_not_zero(adapter->vf_res->max_mtu, max_frame);
+	max_frame = min(max_frame, IAVF_MAX_FRAME_SIZE);
 
 	if (adapter->current_op != VIRTCHNL_OP_UNKNOWN) {
 		/* bail because we already have a command pending */

---
base-commit: 39938b43216c6b673630304413616042d6cced3f
change-id: 20261209-iavf-v2-fa1fc4346e30

Best regards,
--  
Dave Butler <david.butler@appgate.com>

