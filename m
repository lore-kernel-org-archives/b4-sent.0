From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 23 Dec 2026 12:01:30 +0000
Subject: [PATCH v2] vdpa/mlx5: do not use a fixed Toeplitz key for the RX
 TIR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261223-b4-vdpa-rss-key-v2-1-47f5bfd26832@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNyw6CMBBFf4V07RA6RSKu/A/Doo9RChFIB6qE8
 O8Crl2e5NxzF8EUPLG4JosIFD37vtsAT4mwte6eBN5tLDDDQiIqMDlEN2gIzNDSDK68KFNgVuJ
 Zi201BHr4z1G8Vz/myTRkxz2zG7XnsQ/zcRnl7v2vRwkSKHfKWKlVQe7W6Bcx6/dMIbV9OrWiW
 tf1CxO4NTHIAAAA
X-Change-ID: 20261223-b4-vdpa-rss-key-d983b620925a
To: Dragos Tatulea <dtatulea@nvidia.com>, 
 "Michael S. Tsirkin" <mst@redhat.com>, Jason Wang <jasowangio@gmail.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 Xuan Zhuo <xuanzhuo@linux.alibaba.com>
Cc: virtualization@lists.linux.dev, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798027290; l=4876;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=zU0se1SuwFhktvtqeatOxCdj2RS3Cps3Tocx3lDGGnk=;
 b=2wEfPwXQ2nPreFgA91ueb3/MJWom66lHpst/mb7tMNZTMGRMB/EFg+jntbV9KYkHVywHhfPDr
 ABiGkoyMsXEBB9HSh4v6I6JmFIyb48HcZF4HvS+YMswo+I52oBin/V8
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

create_tir() programs a fixed, built-in Toeplitz key, so which receive
virtqueue a guest flow lands on depends only on its 4-tuple, and anyone
with the driver source can compute it. A remote sender can therefore
pick flows that share a chosen flow's virtqueue (and vCPU), defeating
the spreading the TIR exists to provide.

Give each device its own random key, generated once when the device is
added and kept across teardown and setup.

netdev_rss_key_fill() is not used, for two reasons. The guest can see
which virtqueue each of its flows arrives on, and Toeplitz is linear in
the key, so a guest could solve for the host-wide key that the host's
own NICs use. And the TIR hashes symmetrically
(rx_hash_symmetric, i.e. RXH_XFRM_SYM_OR_XOR), so each port enters the
hash twice, as sport | dport and sport ^ dport. The fixup in
netdev_rss_key_fill() sets the key bit that maps a field's lowest bit
to hash bit 0 at every 16-bit offset. With the two port fields on
16-bit boundaries, flipping bit 0 of sport for an even dport flips both
inputs and the two contributions cancel, so with two virtqueues sport 2k
and 2k + 1 always share a queue (Sashiko pointed this out on v1; a
simulation of the fixup agrees).

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
See the patch description.
---
Changes in v2:
- Use a per-device get_random_bytes() key instead of
  netdev_rss_key_fill() fixup cancels under the symmetric (OR/XOR) hash
  this TIR uses (both points from Sashiko's review of v1).
- Drop RFC: v1 asked which key to use; the second point settles it.
- Link to v1: https://patch.msgid.link/20261223-b4-vdpa-rss-key-v1-1-e4d3bc1a36ed@jamessawyer.co.uk

To: Dragos Tatulea <dtatulea@nvidia.com>
To: "Michael S. Tsirkin" <mst@redhat.com>
To: Jason Wang <jasowangio@gmail.com>
To: Eugenio Pérez <eperezma@redhat.com>
To: Xuan Zhuo <xuanzhuo@linux.alibaba.com>
Cc: virtualization@lists.linux.dev
netdev_rss_key_fill(): keeps the host-wide key from guests, and the
---
 drivers/vdpa/mlx5/net/mlx5_vnet.c | 10 ++++------
 drivers/vdpa/mlx5/net/mlx5_vnet.h |  2 ++
 2 files changed, 6 insertions(+), 6 deletions(-)

diff --git a/drivers/vdpa/mlx5/net/mlx5_vnet.c b/drivers/vdpa/mlx5/net/mlx5_vnet.c
index a175f734517d..aa2b1b7ddcd7 100644
--- a/drivers/vdpa/mlx5/net/mlx5_vnet.c
+++ b/drivers/vdpa/mlx5/net/mlx5_vnet.c
@@ -2,6 +2,7 @@
 /* Copyright (c) 2020 Mellanox Technologies Ltd. */
 
 #include <linux/module.h>
+#include <linux/random.h>
 #include <linux/vdpa.h>
 #include <linux/vringh.h>
 #include <uapi/linux/virtio_net.h>
@@ -1822,11 +1823,6 @@ static int create_tir(struct mlx5_vdpa_net *ndev)
 #define HASH_IP_L4PORTS                                                                            \
 	(MLX5_HASH_FIELD_SEL_SRC_IP | MLX5_HASH_FIELD_SEL_DST_IP | MLX5_HASH_FIELD_SEL_L4_SPORT |  \
 	 MLX5_HASH_FIELD_SEL_L4_DPORT)
-	static const u8 rx_hash_toeplitz_key[] = { 0x2c, 0xc6, 0x81, 0xd1, 0x5b, 0xdb, 0xf4, 0xf7,
-						   0xfc, 0xa2, 0x83, 0x19, 0xdb, 0x1a, 0x3e, 0x94,
-						   0x6b, 0x9e, 0x38, 0xd9, 0x2c, 0x9c, 0x03, 0xd1,
-						   0xad, 0x99, 0x44, 0xa7, 0xd9, 0x56, 0x3d, 0x59,
-						   0x06, 0x3c, 0x25, 0xf3, 0xfc, 0x1f, 0xdc, 0x2a };
 	void *rss_key;
 	void *outer;
 	void *tirc;
@@ -1844,7 +1840,8 @@ static int create_tir(struct mlx5_vdpa_net *ndev)
 	MLX5_SET(tirc, tirc, rx_hash_symmetric, 1);
 	MLX5_SET(tirc, tirc, rx_hash_fn, MLX5_RX_HASH_FN_TOEPLITZ);
 	rss_key = MLX5_ADDR_OF(tirc, tirc, rx_hash_toeplitz_key);
-	memcpy(rss_key, rx_hash_toeplitz_key, sizeof(rx_hash_toeplitz_key));
+	BUILD_BUG_ON(sizeof(ndev->rss_key) != MLX5_FLD_SZ_BYTES(tirc, rx_hash_toeplitz_key));
+	memcpy(rss_key, ndev->rss_key, sizeof(ndev->rss_key));
 
 	outer = MLX5_ADDR_OF(tirc, tirc, rx_hash_field_selector_outer);
 	MLX5_SET(rx_hash_field_select, outer, l3_prot_type, MLX5_L3_PROT_TYPE_IPV4);
@@ -3922,6 +3919,7 @@ static int mlx5_vdpa_dev_add(struct vdpa_mgmt_dev *v_mdev, const char *name,
 		return PTR_ERR(ndev);
 
 	ndev->mvdev.max_vqs = max_vqs;
+	get_random_bytes(ndev->rss_key, sizeof(ndev->rss_key));
 	mvdev = &ndev->mvdev;
 	mvdev->mdev = mdev;
 	/* cpu_to_mlx5vdpa16() below depends on this flag */
diff --git a/drivers/vdpa/mlx5/net/mlx5_vnet.h b/drivers/vdpa/mlx5/net/mlx5_vnet.h
index 00e79a7d0be8..d88e6b9056c1 100644
--- a/drivers/vdpa/mlx5/net/mlx5_vnet.h
+++ b/drivers/vdpa/mlx5/net/mlx5_vnet.h
@@ -59,6 +59,8 @@ struct mlx5_vdpa_net {
 	bool needs_teardown;
 	u32 cur_num_vqs;
 	u32 rqt_size;
+	/* Toeplitz key of the RX TIR, private to this device */
+	u8 rss_key[40];
 	bool nb_registered;
 	struct notifier_block nb;
 	struct vdpa_callback config_cb;

---
base-commit: 52ea7895c537e60cb3b6e15831ab729d3f9fac2e
change-id: 20261223-b4-vdpa-rss-key-d983b620925a

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

