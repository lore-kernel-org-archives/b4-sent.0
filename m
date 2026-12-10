From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Thu, 10 Dec 2026 16:44:03 +0700
Subject: [PATCH net] vlan: Inherit rx_uses_md_dst in the MACsec offload ops
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-kbug-l1985-v1-1-b68ee72a9b00@gmail.com>
X-B4-Tracking: v=1; b=H4sIAGJ0GmsC/yWMwQqDMBAFf0XeuYHsiqL9ldKD0VVXS1oSLQXx3
 431OAMzG6IElYh7tiHIV6O+fQK6ZWjHxg9itEsMtlwSkzWzWwfzoroqTMOSk3Ul1zkjBZ8gvf7
 +swe8LHheMq5uknY5N9j3A0BcUjFzAAAA
X-Change-ID: 20261210-kbug-l1985-a2e310b62932
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Sabrina Dubroca <sd@queasysnail.net>, 
 Rahul Rameshbabu <rrameshbabu@nvidia.com>, 
 Benjamin Poirier <bpoirier@nvidia.com>, Cosmin Ratiu <cratiu@nvidia.com>, 
 netdev@vger.kernel.org, stable@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796895842; l=3768;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=CuKelGmixiDnFzvS89L9wVJyu41cJtGUTXbwvfQNxQE=;
 b=GuMK7hW+Ai9QOikcqt561412DtcjGgWealHUprzHuoFcIQpXJ0Z44M+oUhw2P1yIurP+dxOu7
 qJXKQEjhd3NDty7Hkmu8Pkxeso4POtTycnHKh2GZNlVVVWRVfSYO3//
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For an offloaded MACsec device on top of a VLAN, handle_not_macsec()
reads rx_uses_md_dst from the VLAN's macsec_ops, which forward to the
real device but leave the flag unset. Frames the hardware did not
decrypt are then not skipped and reach the MACsec device through the
destination address, multicast and promiscuous fallback, although the
real device marks decrypted frames with a MACsec metadata dst.

Add a second set of VLAN ops with the flag set and use it when the real
device's ops have it set. The flag cannot be set for all VLANs:
octeontx2 also offloads MACsec on VLANs and does not use a metadata
dst, so its frames must keep using the fallback.

The issue was confirmed by reading the code. It was not triggered, as
that needs an mlx5 NIC with MACsec offload and a MACsec device on a
VLAN. The fix was compile-tested only, not runtime tested and not
tested on hardware.

Found by a static analysis tool.

Fixes: 475747a19316 ("macsec: Enable devices to advertise whether they update sk_buff md_dst during offloads")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): net/8021q/vlan_dev.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 net/8021q/vlan_dev.c | 36 ++++++++++++++++++++++++++++++++++++
 1 file changed, 36 insertions(+)

diff --git a/net/8021q/vlan_dev.c b/net/8021q/vlan_dev.c
index 401ae08f16f4..e5e4011f15f2 100644
--- a/net/8021q/vlan_dev.c
+++ b/net/8021q/vlan_dev.c
@@ -552,6 +552,9 @@ static const struct device_type vlan_type = {
 };
 
 static const struct net_device_ops vlan_netdev_ops;
+#if IS_ENABLED(CONFIG_MACSEC)
+static const struct macsec_ops macsec_offload_md_dst_ops;
+#endif
 
 static int vlan_dev_init(struct net_device *dev)
 {
@@ -579,6 +582,11 @@ static int vlan_dev_init(struct net_device *dev)
 	if (real_dev->vlan_features & NETIF_F_HW_MACSEC)
 		dev->hw_features |= NETIF_F_HW_MACSEC;
 
+#if IS_ENABLED(CONFIG_MACSEC)
+	if (real_dev->macsec_ops && real_dev->macsec_ops->rx_uses_md_dst)
+		dev->macsec_ops = &macsec_offload_md_dst_ops;
+#endif
+
 	dev->features |= dev->hw_features;
 	dev->lltx = true;
 	dev->fcoe_mtu = true;
@@ -1042,6 +1050,34 @@ static const struct macsec_ops macsec_offload_ops = {
 	.mdo_get_rx_sa_stats = vlan_macsec_get_rx_sa_stats,
 };
 
+static const struct macsec_ops macsec_offload_md_dst_ops = {
+	/* Device wide */
+	.mdo_dev_open = vlan_macsec_dev_open,
+	.mdo_dev_stop = vlan_macsec_dev_stop,
+	/* SecY */
+	.mdo_add_secy = vlan_macsec_add_secy,
+	.mdo_upd_secy = vlan_macsec_upd_secy,
+	.mdo_del_secy = vlan_macsec_del_secy,
+	/* Security channels */
+	.mdo_add_rxsc = vlan_macsec_add_rxsc,
+	.mdo_upd_rxsc = vlan_macsec_upd_rxsc,
+	.mdo_del_rxsc = vlan_macsec_del_rxsc,
+	/* Security associations */
+	.mdo_add_rxsa = vlan_macsec_add_rxsa,
+	.mdo_upd_rxsa = vlan_macsec_upd_rxsa,
+	.mdo_del_rxsa = vlan_macsec_del_rxsa,
+	.mdo_add_txsa = vlan_macsec_add_txsa,
+	.mdo_upd_txsa = vlan_macsec_upd_txsa,
+	.mdo_del_txsa = vlan_macsec_del_txsa,
+	/* Statistics */
+	.mdo_get_dev_stats = vlan_macsec_get_dev_stats,
+	.mdo_get_tx_sc_stats = vlan_macsec_get_tx_sc_stats,
+	.mdo_get_tx_sa_stats = vlan_macsec_get_tx_sa_stats,
+	.mdo_get_rx_sc_stats = vlan_macsec_get_rx_sc_stats,
+	.mdo_get_rx_sa_stats = vlan_macsec_get_rx_sa_stats,
+	.rx_uses_md_dst = true,
+};
+
 #endif
 
 static const struct ethtool_ops vlan_ethtool_ops = {

---
base-commit: f19082084d60cac532a1be84a9a1d95fadc5416f
change-id: 20261210-kbug-l1985-a2e310b62932

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

